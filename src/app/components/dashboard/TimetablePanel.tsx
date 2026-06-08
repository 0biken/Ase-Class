import { Clock } from 'lucide-react';
import { ClayCard } from './ClayCard';

export function TimetablePanel() {
  const classes = [
    { time: '10:00 AM', code: 'CSC 411', status: 'completed', venue: 'Hall A' },
    { time: '14:00 PM', code: 'MTH 302', status: 'upcoming', venue: 'Hall C' },
    { time: '16:00 PM', code: 'PHY 201', status: 'pending', venue: 'Lab 3' },
  ];

  return (
    <div className="space-y-6">
      <h2 className="text-lg font-semibold text-[var(--clay-text-primary)]">Today's Schedule</h2>

      {classes.map((cls, index) => (
        <ClayCard key={index} className="p-4">
          <div className="flex items-start gap-3">
            <div className={`w-3 h-3 rounded-full mt-1 ${
              cls.status === 'completed' ? 'bg-[var(--clay-text-muted)]' :
              cls.status === 'upcoming' ? 'bg-[var(--clay-accent)] animate-pulse' :
              'bg-[var(--clay-text-muted)]/30'
            }`} />

            <div className="flex-1">
              <div className="flex items-center gap-2 text-sm text-[var(--clay-text-muted)]">
                <Clock className="w-4 h-4" />
                <span>{cls.time}</span>
              </div>
              <h3 className={`text-base font-semibold mt-1 ${
                cls.status === 'completed'
                  ? 'text-[var(--clay-text-muted)] line-through'
                  : 'text-[var(--clay-text-primary)]'
              }`}>
                {cls.code}
              </h3>
              <p className="text-sm text-[var(--clay-text-muted)]">{cls.venue}</p>
            </div>
          </div>
        </ClayCard>
      ))}
    </div>
  );
}
