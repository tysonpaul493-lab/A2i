import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../services/location_service.dart';
import '../services/storage_service.dart';

class ApiClient {
  late final Dio _dio;
  final StorageService _storageService;
  final void Function()? onHostSwitched;
  String _baseUrl = AppConstants.defaultBaseUrl;
  DateTime? _lastBackendProbeFailedAt;

  ApiClient(this._storageService, {this.onHostSwitched}) {
    _dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storageService.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          debugPrint('🌐 [API Request] ${options.method} ${options.uri}');
          return handler.next(options);
        },
        onResponse: (response, handler) {
          debugPrint(
            '✅ [API Response ${response.statusCode}] ${response.requestOptions.uri}',
          );
          return handler.next(response);
        },
        onError: (DioException error, handler) {
          debugPrint(
            '⚠️ [API Error] ${error.message} on ${error.requestOptions.uri}',
          );
          return handler.next(error);
        },
      ),
    );
  }

  void updateBaseUrl(String newUrl) {
    _baseUrl = newUrl;
    _dio.options.baseUrl = newUrl;
  }

  /// Sync Dio base URL with current [AppConstants.defaultBaseUrl]
  void refreshBaseUrl() {
    updateBaseUrl(AppConstants.defaultBaseUrl);
  }

  /// Fast parallel probe of candidate hosts and lock onto the first healthy one instantly
  static Future<String?> resolveReachableHost({
    String? excludeHost,
    Duration timeout = const Duration(milliseconds: 2500),
  }) async {
    if (AppConstants.hasCustomServerHost ||
        AppConstants.configuredApiUrl.isNotEmpty) {
      if (excludeHost == null || excludeHost != AppConstants.effectiveHost) {
        return AppConstants.effectiveHost;
      }
    }

    final candidates = AppConstants.candidateHosts
        .where((h) => excludeHost == null || h != excludeHost)
        .toList();

    if (candidates.isEmpty) return null;

    final completer = Completer<String?>();
    var pending = candidates.length;

    for (final host in candidates) {
      final probe = Dio(
        BaseOptions(
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
        ),
      );

      probe.get('${AppConstants.baseUrlForHost(host)}/health').then((resp) {
        if (resp.statusCode == 200 && !completer.isCompleted) {
          AppConstants.setRuntimeFallbackHost(host);
          completer.complete(host);
        }
      }).catchError((_) {
        // Probe failed on this host
      }).whenComplete(() {
        probe.close();
        pending--;
        if (pending == 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      });
    }

    return completer.future;
  }

  Future<Response<dynamic>> _executeWithFailover(
    Future<Response<dynamic>> Function() requestFn,
  ) async {
    try {
      return await requestFn();
    } on DioException catch (e) {
      final isConnectivityFailure =
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.error is SocketException;

      if (isConnectivityFailure) {
        final failedHost = AppConstants.effectiveHost;
        final nextHost = await resolveReachableHost(excludeHost: failedHost);
        if (nextHost != null && nextHost != failedHost) {
          AppConstants.setServerHost(null);
          AppConstants.setRuntimeFallbackHost(nextHost);
          refreshBaseUrl();
          onHostSwitched?.call();
          return await requestFn();
        }
      }
      rethrow;
    }
  }

  /// Ping dispatch server health endpoint to verify connectivity
  Future<bool> checkHealth() async {
    try {
      final response = await _executeWithFailover(
        () => _dio.get(
          '/health',
          options: Options(
            sendTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 4),
          ),
        ),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Dio get dio => _dio;

  /// Send Phone OTP via dispatch server first, with offline demo fallback
  Future<Map<String, dynamic>> sendOtp(String phone) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.post('/auth/otp/send', data: {'phone': phone}),
      );
      if (response.data is Map<String, dynamic>) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      return {
        'status': 'success',
        'message': 'OTP sent successfully to $phone.',
      };
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  /// Verify OTP and return user + auth token
  Future<Map<String, dynamic>> verifyOtp(String phone, String otp) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.post('/auth/otp/verify', data: {'phone': phone, 'otp': otp}),
      );
      if (response.data['token'] != null) {
        await _storageService.saveToken(response.data['token']);
      }
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        final msg =
            (e.response?.data is Map && e.response?.data['message'] != null)
            ? e.response!.data['message'].toString()
            : 'Invalid or expired verification code.';
        return {'status': 'error', 'message': msg};
      }
      return {'status': 'error', 'message': e.toString()};
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  /// Lookup existing user profile by phone number from server
  Future<Map<String, dynamic>?> lookupUser(String phone) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.get('/auth/lookup-user', queryParameters: {'phone': phone}),
      );
      if (response.data is Map && response.data['user'] is Map) {
        return Map<String, dynamic>.from(response.data['user'] as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Verify user login with registered mobile number and physical SIM verification
  Future<Map<String, dynamic>> loginUser(
    String phone, {
    String? name,
    String? simNumber,
    List<String>? simNumbers,
    bool? hasSim,
    bool? hasPermission,
    String? carrier,
  }) async {
    try {
      final payload = <String, dynamic>{
        'phone': phone,
        'platform': kIsWeb ? 'web' : Platform.operatingSystem,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (simNumber != null && simNumber.trim().isNotEmpty) 'sim_number': simNumber.trim(),
        if (simNumbers != null && simNumbers.isNotEmpty) 'sim_numbers': simNumbers,
        'has_sim': ?hasSim,
        'has_permission': ?hasPermission,
        if (carrier != null && carrier.trim().isNotEmpty) 'carrier': carrier.trim(),
      };
      final response = await _executeWithFailover(
        () => _dio.post('/user/auth/login', data: payload),
      );
      if (response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        if (data['token'] != null) {
          await _storageService.saveToken(data['token'].toString());
        }
        return data;
      }
      return {'status': 'success'};
    } on DioException catch (e) {
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        return {
          'status': 'error',
          'is_registered': false,
          'message': e.response!.data['message'].toString(),
        };
      }
      return {
        'status': 'error',
        'is_registered': false,
        'message': 'Security or network error: Unable to verify mobile number.',
      };
    } catch (e) {
      return {
        'status': 'error',
        'is_registered': false,
        'message': 'Connection error. Please try again.',
      };
    }
  }

  /// Revoke current user token on logout
  Future<void> logoutUser() async {
    try {
      await _dio.post('/user/auth/logout');
    } catch (_) {}
  }

  /// Register new emergency user profile
  Future<Map<String, dynamic>> registerUser({
    required String name,
    required String phone,
    String? bloodGroup,
    String? emergencyNotes,
  }) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.post('/user/auth/register', data: {
          'name': name,
          'phone': phone,
          'blood_group': bloodGroup ?? '',
          'emergency_notes': emergencyNotes ?? '',
        }),
      );
      if (response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        if (data['token'] != null) {
          await _storageService.saveToken(data['token'].toString());
        }
        return data;
      }
      return {'status': 'success'};
    } on DioException catch (e) {
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        return {
          'status': 'error',
          'message': e.response!.data['message'].toString(),
        };
      }
      return {
        'status': 'error',
        'message': 'Registration error. Please check your network and try again.',
      };
    } catch (e) {
      return {
        'status': 'error',
        'message': e.toString(),
      };
    }
  }

  /// Create Emergency Ambulance Booking
  Future<Map<String, dynamic>> createBooking(
    Map<String, dynamic> bookingData,
  ) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.post('/bookings', data: bookingData),
      );
      if (response.data is Map<String, dynamic>) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      return {'status': 'success', 'booking': response.data};
    } catch (e) {
      debugPrint('⚠️ [API Client] Real /bookings call error: $e');
      final msg = (e is DioException && e.response?.data is Map && e.response?.data['message'] != null)
          ? e.response!.data['message'].toString()
          : 'Emergency dispatch error: $e';
      return {'status': 'error', 'message': msg};
    }
  }

  /// Get Booking Status by ID from backend
  Future<Map<String, dynamic>> getBooking(String bookingId) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.get('/bookings/$bookingId'),
      );
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  /// Cancel Booking
  Future<Map<String, dynamic>> cancelBooking(
    String bookingId,
    String reason,
  ) async {
    try {
      final response = await _executeWithFailover(
        () =>
            _dio.post('/bookings/$bookingId/cancel', data: {'reason': reason}),
      );
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  /// Update User Profile
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.put('/user/profile', data: data),
      );
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  /// Relay trip chat message to backend and active ambulance driver
  Future<Map<String, dynamic>> sendChatMessage(
    String bookingId,
    String message, {
    String sender = 'user',
  }) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.post(
          '/bookings/$bookingId/chat',
          data: {'message': message, 'sender': sender},
        ),
      );
      if (response.data is Map<String, dynamic>) {
        return Map<String, dynamic>.from(response.data as Map);
      }
      return {'status': 'success'};
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  /// Fetch Nearby Hospitals from LifeRoute backend, with fast direct OpenStreetMap Nominatim/Overpass fallback
  Future<List<Map<String, dynamic>>> getNearbyHospitals(
    double lat,
    double lng, {
    String? category,
  }) async {
    if (lat == 0.0 && lng == 0.0) return [];

    final skipBackendBriefly = !AppConstants.hasCustomServerHost &&
        AppConstants.configuredApiUrl.isEmpty &&
        _lastBackendProbeFailedAt != null &&
        DateTime.now().difference(_lastBackendProbeFailedAt!).inSeconds < 30;

    if (!skipBackendBriefly) {
      try {
        final response = await _executeWithFailover(
          () => _dio.get(
            '/hospitals/nearby',
            queryParameters: {
              'lat': lat,
              'lng': lng,
              if (category != null && category.isNotEmpty) 'specialty': category,
            },
            options: Options(
              sendTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 10),
            ),
          ),
        );

        if (response.statusCode == 200 && response.data is Map) {
          final data = response.data as Map;
          final rawList = (data['data'] ?? data['hospitals']) as List?;
          if (rawList != null && rawList.isNotEmpty) {
            _lastBackendProbeFailedAt = null;
            final list = rawList
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList();
            return _filterAndSortHospitals(list, category);
          }
        }
      } catch (e) {
        _lastBackendProbeFailedAt = DateTime.now();
        debugPrint('⚠️ LifeRoute backend nearby hospitals error: $e');
      }
    }

    // Fallback: Query OpenStreetMap Nominatim (fast, reliable) then Overpass if needed
    final osmList = await _fetchNearbyHospitalsFromOsm(lat, lng);
    if (osmList.isNotEmpty) {
      return _filterAndSortHospitals(osmList, category);
    }

    return [];
  }

  bool _isExcludedMedicalPlace(String name, String category, String type) {
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty || lower == 'hospital' || lower == 'clinic') return true;
    const excludedCategories = {'highway', 'building', 'boundary', 'place', 'landuse'};
    if (excludedCategories.contains(category) &&
        type != 'hospital' &&
        !lower.contains('hospital')) {
      return true;
    }
    const excludedTypes = {
      'food_court',
      'restaurant',
      'cafe',
      'bus_stop',
      'pharmacy',
      'chemist',
      'veterinary',
    };
    if (excludedTypes.contains(type)) return true;
    const excludedKeywords = [
      'canteen',
      'pharmacy',
      'medicals',
      'medical shop',
      'veterinary',
      'pet ',
      'ayurveda',
      'homeo',
      'siddha',
      'dental',
      'optical',
    ];
    return excludedKeywords.any(lower.contains);
  }

  Map<String, dynamic>? _mapNominatimPlace(
    dynamic raw,
    double userLat,
    double userLng,
    Set<String> seenNames,
  ) {
    if (raw is! Map) return null;
    final category = (raw['category'] ?? raw['class'] ?? '').toString().toLowerCase();
    final type = (raw['type'] ?? '').toString().toLowerCase();
    final displayName = (raw['display_name'] ?? '').toString();
    final rawName = (raw['name'] ?? '').toString().trim();
    final name = rawName.isNotEmpty
        ? rawName
        : displayName.split(',').first.trim();
    if (_isExcludedMedicalPlace(name, category, type)) return null;

    if (category.isNotEmpty &&
        category != 'amenity' &&
        category != 'healthcare' &&
        type != 'hospital' &&
        type != 'clinic' &&
        !name.toLowerCase().contains('hospital')) {
      return null;
    }

    final norm = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (norm.isEmpty || seenNames.contains(norm)) return null;

    final hLat = double.tryParse((raw['lat'] ?? '').toString());
    final hLng = double.tryParse((raw['lon'] ?? '').toString());
    if (hLat == null || hLng == null || (hLat == 0.0 && hLng == 0.0)) {
      return null;
    }

    final addrMap = raw['address'] is Map ? raw['address'] as Map : const {};
    final addrParts = [
      addrMap['road'] ?? addrMap['street'],
      addrMap['suburb'] ?? addrMap['neighbourhood'] ?? addrMap['residential'],
      addrMap['city'] ?? addrMap['town'] ?? addrMap['village'],
      addrMap['state_district'] ?? addrMap['county'],
      addrMap['state'],
    ].where((v) => v != null && v.toString().trim().isNotEmpty).map((v) => v.toString().trim()).toList();
    final address = addrParts.isNotEmpty
        ? addrParts.join(', ')
        : (displayName.isNotEmpty
            ? displayName
            : '${hLat.toStringAsFixed(4)}, ${hLng.toStringAsFixed(4)}');

    final extratags = raw['extratags'] is Map ? raw['extratags'] as Map : const {};
    final phone = (extratags['emergency:phone'] ??
            extratags['phone'] ??
            extratags['contact:phone'] ??
            '')
        .toString()
        .trim();
    final isEmergency = extratags['emergency']?.toString().toLowerCase() == 'yes';
    final is24x7 = extratags['opening_hours']?.toString().toLowerCase() == '24/7';
    final lower = name.toLowerCase();
    final services = <String>[
      if (isEmergency || lower.contains('emergency')) 'Emergency',
      if (is24x7) '24x7',
      if (lower.contains('trauma') || lower.contains('accident')) 'Trauma',
      if (lower.contains('icu') || lower.contains('multi') || lower.contains('medical college')) 'ICU',
    ];

    final dist = LocationService.calculateDrivingDistanceKm(userLat, userLng, hLat, hLng);
    if (dist > 45.0) return null;
    final eta = (dist * 2.4).ceil().clamp(2, 120);

    seenNames.add(norm);
    return {
      'id': 'osm-nom-${raw['place_id'] ?? raw['osm_id'] ?? seenNames.length}',
      'name': name,
      'address': address,
      'lat': hLat,
      'lng': hLng,
      'distance_km': dist,
      'estimated_drive_time': '$eta min',
      'emergency_phone': phone,
      'emergency_services': services.isNotEmpty ? services : const ['Emergency Care'],
      'has_trauma_center': isEmergency || lower.contains('trauma') || lower.contains('casualty'),
      'has_icu_bed': lower.contains('icu') || lower.contains('multi') || lower.contains('super'),
    };
  }

  Future<List<Map<String, dynamic>>> _fetchNearbyHospitalsFromOsm(
    double lat,
    double lng,
  ) async {
    final osmDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 8),
        headers: {
          'User-Agent': 'LifeRouteEmergency/1.0 (Android Ambulance App)',
          'Accept': 'application/json',
        },
      ),
    );

    final results = <Map<String, dynamic>>[];
    final seenNames = <String>{};

    try {
      // 1. Primary: OpenStreetMap Nominatim bounded search (fast, reliable, real local hospitals)
      final viewboxNear = '${(lng - 0.16).toStringAsFixed(4)},${(lat + 0.16).toStringAsFixed(4)},${(lng + 0.16).toStringAsFixed(4)},${(lat - 0.16).toStringAsFixed(4)}';
      final viewboxGovt = '${(lng - 0.22).toStringAsFixed(4)},${(lat + 0.22).toStringAsFixed(4)},${(lng + 0.22).toStringAsFixed(4)},${(lat - 0.22).toStringAsFixed(4)}';

      final nomResponses = await Future.wait<Response<dynamic>?>([
        osmDio.get(
          'https://nominatim.openstreetmap.org/search',
          queryParameters: {
            'q': 'hospital',
            'format': 'jsonv2',
            'viewbox': viewboxNear,
            'bounded': '1',
            'addressdetails': '1',
            'extratags': '1',
            'limit': '40',
          },
        ).then<Response<dynamic>?>((r) => r).catchError((_) => null),
        osmDio.get(
          'https://nominatim.openstreetmap.org/search',
          queryParameters: {
            'q': 'government hospital',
            'format': 'jsonv2',
            'viewbox': viewboxGovt,
            'bounded': '1',
            'addressdetails': '1',
            'extratags': '1',
            'limit': '15',
          },
        ).then<Response<dynamic>?>((r) => r).catchError((_) => null),
      ]);

      for (final res in nomResponses) {
        if (res != null && res.statusCode == 200 && res.data is List) {
          for (final item in (res.data as List)) {
            final mapped = _mapNominatimPlace(item, lat, lng, seenNames);
            if (mapped != null) {
              results.add(mapped);
            }
          }
        }
      }

      // 2. Secondary: Overpass API if Nominatim returned very few hospitals
      if (results.length < 3) {
        final query =
            '[out:json][timeout:6];('
            'node["amenity"="hospital"]["name"](around:15000,$lat,$lng);'
            'way["amenity"="hospital"]["name"](around:15000,$lat,$lng);'
            ');out center tags 35;';

        const endpoints = [
          'https://overpass-api.de/api/interpreter',
          'https://overpass.kumi.systems/api/interpreter',
        ];

        for (final endpoint in endpoints) {
          try {
            final res = await osmDio.post(
              endpoint,
              data: {'data': query},
              options: Options(contentType: Headers.formUrlEncodedContentType),
            );
            if (res.statusCode == 200 && res.data is Map) {
              final elements = (res.data as Map)['elements'] as List?;
              if (elements != null && elements.isNotEmpty) {
                for (final rawEl in elements) {
                  if (rawEl is! Map) continue;
                  final tags = rawEl['tags'] is Map ? rawEl['tags'] as Map : const {};
                  final name = (tags['name'] ?? tags['official_name'] ?? '').toString().trim();
                  if (name.isEmpty) continue;
                  final norm = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
                  if (seenNames.contains(norm)) continue;

                  final center = rawEl['center'] is Map ? rawEl['center'] as Map : null;
                  final hLat = (rawEl['lat'] as num?)?.toDouble() ??
                      (center?['lat'] as num?)?.toDouble();
                  final hLng = (rawEl['lon'] as num?)?.toDouble() ??
                      (center?['lon'] as num?)?.toDouble();
                  if (hLat == null || hLng == null || (hLat == 0.0 && hLng == 0.0)) {
                    continue;
                  }

                  final addrParts = [
                    tags['addr:housenumber'],
                    tags['addr:street'],
                    tags['addr:suburb'] ?? tags['addr:neighbourhood'],
                    tags['addr:city'] ?? tags['addr:town'] ?? tags['addr:village'],
                    tags['addr:district'],
                    tags['addr:state'],
                  ].where((v) => v != null && v.toString().trim().isNotEmpty).map((v) => v.toString().trim()).toList();
                  final address = (tags['addr:full']?.toString().trim().isNotEmpty == true)
                      ? tags['addr:full'].toString().trim()
                      : (addrParts.isNotEmpty
                          ? addrParts.join(', ')
                          : '${hLat.toStringAsFixed(4)}, ${hLng.toStringAsFixed(4)}');

                  final dist = LocationService.calculateDrivingDistanceKm(lat, lng, hLat, hLng);
                  final eta = (dist * 2.4).ceil().clamp(2, 120);
                  final lower = name.toLowerCase();
                  final isEmergency = tags['emergency']?.toString().toLowerCase() == 'yes';
                  final services = <String>[
                    if (isEmergency) 'Emergency',
                    if (tags['opening_hours']?.toString().toLowerCase() == '24/7') '24x7',
                  ];

                  seenNames.add(norm);
                  results.add({
                    'id': 'osm-${rawEl['type'] ?? 'node'}-${rawEl['id'] ?? results.length}',
                    'name': name,
                    'address': address,
                    'lat': hLat,
                    'lng': hLng,
                    'distance_km': dist,
                    'estimated_drive_time': '$eta min',
                    'emergency_phone': (tags['emergency:phone'] ?? tags['phone'] ?? tags['contact:phone'] ?? '').toString(),
                    'emergency_services': services.isNotEmpty ? services : const ['Emergency Care'],
                    'has_trauma_center': isEmergency || lower.contains('trauma') || lower.contains('casualty'),
                    'has_icu_bed': lower.contains('icu') || lower.contains('multi') || lower.contains('super'),
                  });
                }
                if (results.isNotEmpty) break;
              }
            }
          } catch (e) {
            debugPrint('⚠️ Overpass fallback failed ($endpoint): $e');
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ Client-side OSM hospital fallback error: $e');
    } finally {
      osmDio.close();
    }

    return results;
  }

  /// Fetch User Booking History from genuine backend database
  Future<List<Map<String, dynamic>>> getBookingHistory({String? phone}) async {
    try {
      final response = await _executeWithFailover(
        () => _dio.get(
          '/bookings/history',
          queryParameters: phone != null && phone.isNotEmpty ? {'phone': phone} : null,
        ),
      );

      if (response.statusCode == 200 && response.data is Map) {
        final data = response.data as Map;
        final list = (data['data'] ?? data['bookings']) as List?;
        if (list != null) {
          return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (e) {
      debugPrint('⚠️ Fetch booking history error: $e');
    }
    return [];
  }

  /// Sort hospitals by genuine surrounding distance while prioritizing nearby Government hospitals
  List<Map<String, dynamic>> _filterAndSortHospitals(
    List<Map<String, dynamic>> list,
    String? category,
  ) {
    list.sort((a, b) {
      final distA = (a['distance_km'] as num?)?.toDouble() ?? 999999.0;
      final distB = (b['distance_km'] as num?)?.toDouble() ?? 999999.0;
      final aGov = _isGovernment(a['name']?.toString() ?? '') && distA <= 25.0;
      final bGov = _isGovernment(b['name']?.toString() ?? '') && distB <= 25.0;
      if (aGov && !bGov) return -1;
      if (!aGov && bGov) return 1;
      return distA.compareTo(distB);
    });
    return list;
  }

  bool _isGovernment(String name) {
    final lower = name.toLowerCase();
    return lower.contains('government') ||
        lower.contains('govt') ||
        lower.contains('general hospital') ||
        lower.contains('medical college') ||
        lower.contains('district hospital') ||
        lower.contains('taluk') ||
        lower.contains('cmch') ||
        lower.contains('esi');
  }
}
