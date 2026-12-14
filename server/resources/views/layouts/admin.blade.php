<!DOCTYPE html>
<html lang="en" class="h-full bg-slate-50">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta name="csrf-token" content="{{ csrf_token() }}">
    <link rel="icon" type="image/png" href="/app_logo.png" />
    <link rel="icon" href="/favicon.ico" />
    <title>@yield('title', 'Central Command') | ஆல் இந்தியா தமிழ் அன்னை அறக்கட்டளை</title>

    <!-- Tailwind CSS CDN -->
    <script src="https://cdn.tailwindcss.com"></script>
    <script>
        tailwind.config = {
            theme: {
                extend: {
                    colors: {
                        clinical: {
                            50: '#f8fafc',
                            100: '#f1f5f9',
                            200: '#e2e8f0',
                            500: '#0f766e',
                            600: '#0d9488',
                            700: '#047857'
                        }
                    }
                }
            }
        }
    </script>

    <!-- Leaflet CSS & JS for Live Maps -->
    <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
    <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>

    <style>
        @import url('https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800&family=Noto+Sans+Tamil:wght@500;600;700;800&display=swap');
        body { font-family: 'Inter', 'Noto Sans Tamil', system-ui, -apple-system, sans-serif; }
        .no-scrollbar::-webkit-scrollbar { display: none; }
        .no-scrollbar { -ms-overflow-style: none; scrollbar-width: none; }
        .custom-scrollbar::-webkit-scrollbar { width: 6px; height: 6px; }
        .custom-scrollbar::-webkit-scrollbar-track { background: #f1f5f9; }
        .custom-scrollbar::-webkit-scrollbar-thumb { background: #cbd5e1; border-radius: 4px; }
        .custom-scrollbar::-webkit-scrollbar-thumb:hover { background: #94a3b8; }
    </style>
</head>
<body class="min-h-screen bg-slate-50 text-slate-800 flex flex-col antialiased">

    @php
        $adminUserName = trim((string) session('admin_user.name', 'Central Commander'));
        $adminRoleName = trim((string) session('admin_user.role_name', 'Command Administrator'));
        $adminSubtitle = ($adminRoleName !== '' && strcasecmp($adminRoleName, $adminUserName) !== 0)
            ? $adminRoleName
            : 'Emergency Dispatch Portal';
        $adminInitial = strtoupper(mb_substr($adminUserName !== '' ? $adminUserName : 'A', 0, 1));
    @endphp

    <!-- Top Clinical Navigation Header (Two-Tier Full Width, Zero Clipping) -->
    <header class="bg-white border-b border-slate-200 sticky top-0 z-50 shadow-sm w-full">
        <div class="w-full px-4 sm:px-6 lg:px-8 py-3 flex flex-wrap items-center justify-between gap-4">
            <!-- Brand & Official Trust Name -->
            <a href="{{ route('admin.dashboard') }}" class="flex items-center gap-3.5 min-w-0 group">
                <div class="w-11 h-11 rounded-full bg-white border border-teal-200 flex items-center justify-center shadow-sm overflow-hidden shrink-0 p-0.5">
                    <img src="/app_logo.png" alt="ஆல் இந்தியா தமிழ் அன்னை அறக்கட்டளை Logo" class="w-full h-full object-contain rounded-full" />
                </div>
                <div class="min-w-0">
                    <div class="flex flex-wrap items-center gap-2">
                        <span class="text-sm sm:text-base lg:text-lg font-extrabold tracking-tight text-slate-900 leading-snug">
                            ஆல் இந்தியா தமிழ் அன்னை அறக்கட்டளை
                        </span>
                        <span class="inline-flex items-center px-2.5 py-0.5 text-[10px] font-bold bg-teal-50 text-teal-700 border border-teal-200 rounded-md uppercase tracking-wider shrink-0">
                            Command
                        </span>
                    </div>
                    <span class="text-xs text-sky-600 font-semibold block leading-snug mt-0.5">
                        தமிழ்நாடு அவசர ஊர்தி கட்டுப்பாட்டு மையம்
                    </span>
                </div>
            </a>

            <!-- Right Profile & Logout -->
            <div class="flex items-center gap-3 shrink-0 ml-auto">
                <div class="flex items-center gap-2.5 px-3 py-1.5 rounded-xl bg-slate-50 border border-slate-200">
                    <div class="w-8 h-8 rounded-lg bg-teal-600 text-white flex items-center justify-center font-bold text-xs shrink-0">
                        {{ $adminInitial }}
                    </div>
                    <div class="hidden sm:block text-left leading-tight">
                        <div class="text-xs font-bold text-slate-800 whitespace-nowrap">{{ $adminUserName }}</div>
                        <div class="text-[11px] text-slate-500 whitespace-nowrap mt-0.5">{{ $adminSubtitle }}</div>
                    </div>
                </div>
                <form action="{{ route('admin.logout') }}" method="POST" class="inline-flex m-0">
                    @csrf
                    <button type="submit" title="Terminate Session" class="inline-flex items-center justify-center gap-1.5 px-3 py-2 text-xs font-semibold text-slate-600 hover:text-red-600 hover:bg-red-50 rounded-xl transition border border-slate-200 hover:border-red-200 whitespace-nowrap">
                        <svg class="w-4 h-4 shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1" />
                        </svg>
                        <span class="hidden sm:inline">Sign Out</span>
                    </button>
                </form>
            </div>
        </div>

        <!-- Secondary Navigation Strip -->
        <div class="border-t border-slate-100 bg-slate-50/75">
            <div class="w-full px-4 sm:px-6 lg:px-8 py-2">
                <nav class="flex items-center gap-1.5 overflow-x-auto no-scrollbar">
                    <a href="{{ route('admin.dashboard') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.dashboard') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Dashboard
                    </a>
                    <a href="{{ route('admin.live-map') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.live-map') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Live Map
                    </a>
                    <a href="{{ route('admin.bookings') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.bookings') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Emergency Trips
                    </a>
                    <a href="{{ route('admin.drivers') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.drivers') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Paramedics
                    </a>
                    <a href="{{ route('admin.ambulances') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.ambulances') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Ambulance Fleet
                    </a>
                    <a href="{{ route('admin.hospitals') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.hospitals') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Hospitals
                    </a>
                    <a href="{{ route('admin.users') }}" class="inline-flex items-center justify-center px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold whitespace-nowrap shrink-0 transition {{ request()->routeIs('admin.users') ? 'bg-teal-600 text-white shadow-xs' : 'text-slate-600 hover:text-slate-900 hover:bg-white' }}">
                        Citizens
                    </a>
                </nav>
            </div>
        </div>
    </header>

    <!-- Global Toast Alert Container -->
    <div id="toast-container" class="fixed top-24 right-6 z-50 flex flex-col space-y-2 pointer-events-none"></div>

    <!-- Flash Messages from Laravel Session -->
    @if(session('success') || session('warning') || session('error'))
    <div class="w-full px-4 sm:px-6 lg:px-8 pt-4 space-y-2">
        @if(session('success'))
            <div class="px-4 py-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-sm flex items-center justify-between gap-3 shadow-xs">
                <div class="flex items-center gap-3 min-w-0">
                    <svg class="w-5 h-5 text-emerald-600 shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                    </svg>
                    <span class="font-medium">{{ session('success') }}</span>
                </div>
                <button onclick="this.parentElement.remove()" class="w-7 h-7 inline-flex items-center justify-center rounded-lg text-emerald-500 hover:text-emerald-700 hover:bg-emerald-100 shrink-0">&times;</button>
            </div>
        @endif

        @if(session('warning'))
            <div class="px-4 py-3 rounded-xl bg-amber-50 border border-amber-200 text-amber-800 text-sm flex items-center justify-between gap-3 shadow-xs">
                <div class="flex items-center gap-3 min-w-0">
                    <svg class="w-5 h-5 text-amber-600 shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" />
                    </svg>
                    <span class="font-medium">{{ session('warning') }}</span>
                </div>
                <button onclick="this.parentElement.remove()" class="w-7 h-7 inline-flex items-center justify-center rounded-lg text-amber-500 hover:text-amber-700 hover:bg-amber-100 shrink-0">&times;</button>
            </div>
        @endif

        @if(session('error'))
            <div class="px-4 py-3 rounded-xl bg-red-50 border border-red-200 text-red-800 text-sm flex items-center justify-between gap-3 shadow-xs">
                <div class="flex items-center gap-3 min-w-0">
                    <svg class="w-5 h-5 text-red-600 shrink-0" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2m7-2a9 9 0 11-18 0 9 9 0 0118 0z" />
                    </svg>
                    <span class="font-medium">{{ session('error') }}</span>
                </div>
                <button onclick="this.parentElement.remove()" class="w-7 h-7 inline-flex items-center justify-center rounded-lg text-red-500 hover:text-red-700 hover:bg-red-100 shrink-0">&times;</button>
            </div>
        @endif
    </div>
    @endif

    <!-- Main Edge-to-Edge Clinical Body -->
    <main class="flex-1 w-full px-4 sm:px-6 lg:px-8 py-6">
        @yield('content')
    </main>

    <!-- Footer -->
    <footer class="bg-white border-t border-slate-200 py-4 w-full text-xs text-slate-500">
        <div class="w-full px-4 sm:px-6 lg:px-8 flex flex-col sm:flex-row items-center justify-between gap-2">
            <div>
                &copy; {{ date('Y') }} ஆல் இந்தியா தமிழ் அன்னை அறக்கட்டளை &bull; Powered by Laravel {{ app()->version() }} &bull; PHP {{ phpversion() }} &bull; {{ strtoupper(config('database.default')) }}
            </div>
            <div class="flex items-center space-x-4">
                <span>Disaster Management Network</span>
                <span>Hospital 108 Emergency Grid</span>
            </div>
        </div>
    </footer>

    <!-- Real-Time WebSocket Listener Script -->
    <script>
        function showNotification(title, message, type = 'info') {
            const container = document.getElementById('toast-container');
            if (!container) return;

            const toast = document.createElement('div');
            toast.className = `pointer-events-auto p-4 rounded-xl shadow-lg border text-sm flex items-start space-x-3 transition-all duration-300 transform translate-x-5 opacity-0 ${
                type === 'emergency' ? 'bg-red-50 border-red-200 text-red-900' :
                type === 'success' ? 'bg-emerald-50 border-emerald-200 text-emerald-900' :
                'bg-blue-50 border-blue-200 text-blue-900'
            }`;

            toast.innerHTML = `
                <div class="shrink-0 mt-0.5">
                    ${type === 'emergency' ? '<span class="relative flex h-3 w-3"><span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-400 opacity-75"></span><span class="relative inline-flex rounded-full h-3 w-3 bg-red-600"></span></span>' : 'ℹ️'}
                </div>
                <div class="flex-1">
                    <div class="font-bold">${title}</div>
                    <div class="text-xs mt-0.5 text-slate-600">${message}</div>
                </div>
            `;

            container.appendChild(toast);
            setTimeout(() => {
                toast.classList.remove('translate-x-5', 'opacity-0');
            }, 50);

            setTimeout(() => {
                toast.classList.add('opacity-0', 'translate-x-5');
                setTimeout(() => toast.remove(), 300);
            }, 6000);
        }

        // Connect to Laravel WebSocket Daemon
        (function initWebSocket() {
            const wsBadge = document.getElementById('ws-status-badge');
            const wsText = document.getElementById('ws-status-text');
            const host = window.location.hostname || 'localhost';
            const wsUrl = 'ws://' + host + ':8080';

            try {
                const socket = new WebSocket(wsUrl);

                socket.onopen = () => {
                    console.log('Central Command connected to Laravel WebSocket server:', wsUrl);
                    if (wsBadge) {
                        wsBadge.className = 'hidden sm:flex items-center space-x-2 px-3 py-1.5 rounded-full text-xs font-semibold bg-emerald-50 text-emerald-700 border border-emerald-200';
                        if (wsText) wsText.innerText = 'WS LIVE (8080)';
                    }
                };

                socket.onmessage = (event) => {
                    try {
                        const data = JSON.parse(event.data);
                        const eventName = data.event || '';
                        const payload = data.data ? (typeof data.data === 'string' ? JSON.parse(data.data) : data.data) : {};

                        if (eventName.includes('NewEmergency') || eventName.includes('BookingCreated')) {
                            showNotification('CRITICAL EMERGENCY DISPATCH', `Booking ${payload.booking_reference || ''} initiated for ${payload.patient_name || 'Emergency Patient'}`, 'emergency');
                        } else if (eventName.includes('TripCancelled') || eventName.includes('BookingCancelled')) {
                            showNotification('TRIP CANCELLED', `Trip ${payload.booking_reference || ''} was cancelled.`, 'emergency');
                        } else if (eventName.includes('BookingAccepted')) {
                            showNotification('AMBULANCE DISPATCHED', `Ambulance assigned to ${payload.booking_reference || ''}`, 'success');
                        }
                    } catch (e) {
                        console.debug('Raw WS ping:', event.data);
                    }
                };

                socket.onerror = () => {
                    if (wsBadge) {
                        wsBadge.className = 'hidden sm:flex items-center space-x-2 px-3 py-1.5 rounded-full text-xs font-semibold bg-amber-50 text-amber-700 border border-amber-200';
                        if (wsText) wsText.innerText = 'POLLING ACTIVE';
                    }
                };

                socket.onclose = () => {
                    setTimeout(initWebSocket, 5000);
                };
            } catch (err) {
                console.warn('WebSocket init error:', err);
            }
        })();
    </script>

    @stack('scripts')
</body>
</html>

