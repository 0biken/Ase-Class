import { cn } from '@/lib/utils';
import { Home, BookOpen, Calendar, Archive, Settings } from 'lucide-react';
import { Avatar, AvatarFallback } from '@/components/ui/avatar';

export function LeftNav() {
  const navItems = [
    { label: 'Dashboard', icon: Home, active: true },
    { label: 'My Courses', icon: BookOpen, active: false },
    { label: 'Timetable', icon: Calendar, active: false },
    { label: 'Community Vault', icon: Archive, active: false },
    { label: 'Settings', icon: Settings, active: false },
  ];

  return (
    <div className="flex flex-col h-full">
      <div className="mb-8">
        <h1 className="text-2xl font-bold text-[var(--clay-text-primary)]">Ase</h1>
      </div>

      <nav className="flex-1 space-y-2">
        {navItems.map((item) => {
          const Icon = item.icon;
          return (
            <button
              key={item.label}
              className={cn(
                'w-full flex items-center gap-3 px-4 py-3 rounded-xl transition-colors',
                item.active
                  ? 'bg-[var(--clay-accent)] text-black font-medium'
                  : 'text-[var(--clay-text-muted)] hover:text-[var(--clay-text-primary)] hover:bg-[var(--clay-card)]'
              )}
            >
              <Icon className="w-5 h-5" />
              <span>{item.label}</span>
            </button>
          );
        })}
      </nav>

      <div className="mt-auto pt-6 border-t border-[var(--clay-text-muted)]/20">
        <div className="flex items-center gap-3">
          <Avatar>
            <AvatarFallback className="bg-[var(--clay-accent)] text-black">OK</AvatarFallback>
          </Avatar>
          <div>
            <p className="text-sm font-medium text-[var(--clay-text-primary)]">Obioma K.</p>
            <p className="text-xs text-[var(--clay-text-muted)]">Matric: 236330</p>
            <p className="text-xs text-[var(--clay-text-muted)]">Computer Science</p>
          </div>
        </div>
      </div>
    </div>
  );
}
