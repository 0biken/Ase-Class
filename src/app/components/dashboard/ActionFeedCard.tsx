import { ClayCard } from './ClayCard';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { AlertCircle, MapPin, Clock } from 'lucide-react';

export function AttendanceCard() {
  return (
    <ClayCard variant="pulse-green" className="border-2 border-[var(--clay-success)]">
      <div className="space-y-4">
        <div>
          <Badge className="mb-2 bg-[var(--clay-success)] text-black">LIVE NOW</Badge>
          <h3 className="text-xl font-semibold text-[var(--clay-text-primary)]">
            CSC 411 - Artificial Intelligence
          </h3>
          <p className="text-[var(--clay-text-muted)] mt-1">Attendance is live.</p>
        </div>

        <div className="flex items-center gap-2 text-[var(--clay-text-muted)]">
          <MapPin className="w-4 h-4" />
          <span>Trenchard Hall</span>
        </div>

        <Button
          className="w-full h-16 rounded-xl bg-[var(--clay-accent)] hover:bg-[var(--clay-accent)]/90 text-black font-semibold text-lg"
        >
          <span>Scan to Log Presence</span>
          <div className="ml-3 w-10 h-10 rounded-full border-4 border-black/20 border-t-black animate-spin" />
        </Button>
      </div>
    </ClayCard>
  );
}

export function VenueChangeCard() {
  return (
    <ClayCard variant="pulse-amber" className="border-2 border-[var(--clay-warning)]">
      <div className="space-y-3">
        <div className="flex items-start gap-3">
          <AlertCircle className="w-6 h-6 text-[var(--clay-warning)] flex-shrink-0 mt-1" />
          <div>
            <Badge className="mb-2 bg-[var(--clay-warning)] text-black">URGENT UPDATE</Badge>
            <h3 className="text-lg font-semibold text-[var(--clay-text-primary)]">
              Venue shifted to Faculty Lab 2
            </h3>
            <p className="text-[var(--clay-text-muted)] mt-2">
              Prof. Joshua has moved today's practical session due to power constraints.
            </p>
          </div>
        </div>

        <Button
          variant="outline"
          className="w-full rounded-xl border-[var(--clay-warning)]"
        >
          Acknowledge
        </Button>
      </div>
    </ClayCard>
  );
}

export function DeadlineCard() {
  return (
    <ClayCard>
      <div className="space-y-4">
        <div>
          <Badge variant="secondary" className="mb-2">PHY 201</Badge>
          <h3 className="text-lg font-semibold text-[var(--clay-text-primary)]">
            Lab Report: Quantum Mechanics
          </h3>
        </div>

        <div className="flex items-center gap-2 text-[var(--clay-warning)]">
          <Clock className="w-4 h-4" />
          <span className="font-medium">Due in 14 Hours (11:59 PM)</span>
        </div>

        <div className="border-2 border-dashed border-[var(--clay-text-muted)] rounded-xl p-6 text-center hover:border-[var(--clay-accent)] transition-colors cursor-pointer">
          <p className="text-[var(--clay-text-muted)]">Drop .pdf or click to upload</p>
        </div>
      </div>
    </ClayCard>
  );
}
