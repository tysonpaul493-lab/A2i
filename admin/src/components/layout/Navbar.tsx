import React, { useState, useEffect } from 'react';
import { 
  Activity, LogOut, Map, CalendarClock, Users2, Building2, UserCheck, Volume2, VolumeX, Truck,
  Radio, FileText, Bell, ShieldCheck
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { liveSocket } from '../../api/liveSocket';
import { NavLink, useLocation } from 'react-router-dom';

export const Navbar: React.FC = () => {
  const { user, logout } = useAuth();
  const location = useLocation();
  const [isMuted, setIsMuted] = useState(liveSocket.getMuted());

  useEffect(() => {
    // Reset horizontal window scroll whenever route changes
    window.scrollTo({ left: 0, top: 0 });
    document.documentElement.scrollLeft = 0;
    document.body.scrollLeft = 0;
  }, [location.pathname]);

  const toggleMute = () => {
    const next = !isMuted;
    liveSocket.setMuted(next);
    setIsMuted(next);
  };

  const navItemClass = ({ isActive }: { isActive: boolean }) =>
    `inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-xl text-xs font-semibold tracking-wide whitespace-nowrap shrink-0 transition-all duration-150 ${
      isActive
        ? 'bg-teal-600 text-white shadow-xs'
        : 'text-slate-600 hover:text-slate-900 hover:bg-white'
    }`;

  const rawName = (user?.name || 'Administrator').trim();
  const rawRole = (user?.role_name || 'Hospital Admin').trim();
  const displayRole = rawRole.toLowerCase() !== rawName.toLowerCase() ? rawRole : 'Command Center Admin';

  return (
    <header className="bg-white/95 border-b border-slate-200 text-slate-900 sticky top-0 z-[1100] backdrop-blur-md shadow-xs w-full">
      {/* Top Tier: Trust Brand & Action Controls */}
      <div className="w-full px-4 sm:px-6 lg:px-8 py-3 flex flex-wrap items-center justify-between gap-4">
        {/* Left: Trust Logo & Official Name */}
        <div className="flex items-center gap-3.5 min-w-0">
          <div className="w-11 h-11 rounded-full bg-white border border-teal-200 shadow-xs shrink-0 overflow-hidden flex items-center justify-center p-0.5">
            <img src="/app_logo.png" alt="ஆல் இந்தியா தமிழ் அன்னை அறக்கட்டளை Logo" className="w-full h-full object-contain rounded-full" />
          </div>
          <div className="min-w-0">
            <div className="flex flex-wrap items-center gap-2">
              <span className="font-extrabold tracking-tight text-sm sm:text-base lg:text-lg text-slate-900 leading-snug">
                ஆல் இந்தியா தமிழ் அன்னை அறக்கட்டளை
              </span>
              <span className="inline-flex items-center text-[10px] font-mono px-2.5 py-0.5 rounded-md bg-teal-50 text-teal-700 border border-teal-200 uppercase tracking-wider font-bold whitespace-nowrap shrink-0">
                COMMAND CENTER
              </span>
            </div>
            <div className="text-xs font-semibold text-sky-600 leading-snug mt-0.5">
              தமிழ்நாடு அவசர ஊர்தி கட்டுப்பாட்டு மையம்
            </div>
          </div>
        </div>

        {/* Right: Audio Siren Control, User Profile & Sign Out */}
        <div className="flex items-center gap-2.5 shrink-0 ml-auto">
          <button
            onClick={toggleMute}
            className={`inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-xl border text-xs font-semibold whitespace-nowrap transition-all duration-150 ${
              isMuted
                ? 'bg-slate-100 text-slate-600 border-slate-200 hover:text-slate-900 hover:bg-slate-200'
                : 'bg-teal-50 text-teal-700 border-teal-200 hover:bg-teal-100'
            }`}
            title={isMuted ? 'Unmute emergency audio siren chimes' : 'Mute emergency siren audio'}
          >
            {isMuted ? <VolumeX className="w-4 h-4 shrink-0" /> : <Volume2 className="w-4 h-4 shrink-0" />}
            <span>{isMuted ? 'Muted' : 'Siren On'}</span>
          </button>

          <div className="flex items-center gap-2.5 px-3 py-1.5 rounded-xl bg-slate-50 border border-slate-200 text-xs">
            <div className="w-7 h-7 rounded-lg bg-teal-600 text-white flex items-center justify-center font-bold text-xs shrink-0">
              {rawName ? rawName[0].toUpperCase() : 'A'}
            </div>
            <div className="hidden sm:block text-left leading-tight">
              <div className="font-bold text-slate-800 whitespace-nowrap">{rawName}</div>
              <div className="text-[10px] text-teal-700 font-mono font-medium capitalize whitespace-nowrap mt-0.5">{displayRole}</div>
            </div>
          </div>

          <button
            onClick={logout}
            className="inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-xl bg-slate-50 text-slate-600 hover:bg-rose-50 hover:text-rose-600 hover:border-rose-200 border border-slate-200 text-xs font-semibold whitespace-nowrap transition shrink-0"
            title="Terminate Administrative Session"
          >
            <LogOut className="w-4 h-4 shrink-0" />
            <span className="hidden md:inline">Sign Out</span>
          </button>
        </div>
      </div>

      {/* Bottom Tier: Full-Width Navigation Tabs */}
      <div className="border-t border-slate-100 bg-slate-50/75">
        <div className="w-full px-4 sm:px-6 lg:px-8 py-2">
          <nav className="flex items-center gap-1.5 overflow-x-auto">
            <NavLink to="/" end className={navItemClass} title="Command Center">
              <Activity className="w-3.5 h-3.5 shrink-0" />
              <span>Command Center</span>
            </NavLink>
            <NavLink to="/tracking" className={navItemClass} title="Fleet Live Map">
              <Map className="w-3.5 h-3.5 shrink-0" />
              <span>Live Map</span>
            </NavLink>
            <NavLink to="/bookings" className={navItemClass} title="Trips & Records">
              <CalendarClock className="w-3.5 h-3.5 shrink-0" />
              <span>Trips</span>
            </NavLink>
            <NavLink to="/drivers" className={navItemClass} title="Paramedics">
              <Users2 className="w-3.5 h-3.5 shrink-0" />
              <span>Paramedics</span>
            </NavLink>
            <NavLink to="/ambulances" className={navItemClass} title="Ambulance Fleet">
              <Truck className="w-3.5 h-3.5 shrink-0" />
              <span>Fleet</span>
            </NavLink>
            <NavLink to="/users" className={navItemClass} title="Citizens">
              <UserCheck className="w-3.5 h-3.5 shrink-0" />
              <span>Citizens</span>
            </NavLink>
            <NavLink to="/hospitals" className={navItemClass} title="Trauma Centers">
              <Building2 className="w-3.5 h-3.5 shrink-0" />
              <span>Hospitals</span>
            </NavLink>
            <NavLink to="/dispatch" className={navItemClass} title="Emergency Dispatch">
              <Radio className="w-3.5 h-3.5 text-rose-500 animate-pulse shrink-0" />
              <span>Dispatch</span>
            </NavLink>
            <NavLink to="/reports" className={navItemClass} title="Reports & Revenue">
              <FileText className="w-3.5 h-3.5 shrink-0" />
              <span>Reports</span>
            </NavLink>
            <NavLink to="/alerts" className={navItemClass} title="Operational Alerts">
              <Bell className="w-3.5 h-3.5 shrink-0" />
              <span>Alerts</span>
            </NavLink>
            <NavLink to="/audit-logs" className={navItemClass} title="Security Audit Trail">
              <ShieldCheck className="w-3.5 h-3.5 shrink-0" />
              <span>Audit</span>
            </NavLink>
          </nav>
        </div>
      </div>
    </header>
  );
};
