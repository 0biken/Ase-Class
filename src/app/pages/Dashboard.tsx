import { DashboardLayout } from '@/components/dashboard/DashboardLayout';
import { LeftNav } from '@/components/dashboard/LeftNav';
import { TimetablePanel } from '@/components/dashboard/TimetablePanel';
import { AttendanceCard, VenueChangeCard, DeadlineCard } from '@/components/dashboard/ActionFeedCard';
import { Button } from '@/components/ui/button';

export default function Dashboard() {
  return (
    <DashboardLayout
      leftNav={<LeftNav />}

      centerFeed={
        <div className="space-y-6">
          <div>
            <h1 className="text-3xl font-bold text-[var(--clay-text-primary)] mb-2">
              Good morning, Obioma.
            </h1>

            <div className="flex gap-2 mt-4">
              {['All', 'Urgent', 'Assignments', 'Resources'].map((filter) => (
                <Button
                  key={filter}
                  variant={filter === 'All' ? 'default' : 'ghost'}
                  className={`rounded-full px-6 ${
                    filter === 'All'
                      ? 'bg-[var(--clay-accent)] text-black hover:bg-[var(--clay-accent)]/90'
                      : 'text-[var(--clay-text-muted)]'
                  }`}
                >
                  {filter}
                </Button>
              ))}
            </div>
          </div>

          <div className="space-y-6">
            <AttendanceCard />
            <VenueChangeCard />
            <DeadlineCard />
          </div>
        </div>
      }

      rightTimetable={<TimetablePanel />}
    />
  );
}
