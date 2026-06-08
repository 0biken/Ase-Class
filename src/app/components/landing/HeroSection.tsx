import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { ClayCard } from '@/components/dashboard/ClayCard';

export function HeroSection() {
  return (
    <section className="relative py-24 px-6">
      <div className="max-w-4xl mx-auto text-center space-y-8">
        <h1 className="text-6xl font-bold text-[var(--clay-text-primary)] leading-tight">
          Orchestrate the Classroom.
        </h1>

        <p className="text-xl text-[var(--clay-text-muted)] max-w-2xl mx-auto">
          A beautifully structured management system that delegates the chaos, protects the lecturer's time,
          and keeps students synchronized.
        </p>

        <Button
          size="lg"
          className="rounded-full px-8 py-6 text-lg bg-[var(--clay-accent)] text-black hover:bg-[var(--clay-accent)]/90 clay-hover"
          style={{ boxShadow: 'var(--shadow-clay-combined)' }}
        >
          Request Access
        </Button>

        <div className="mt-16 perspective-1000">
          <div className="transform rotate-x-12 rotate-y-6">
            <ClayCard className="p-8 max-w-3xl mx-auto">
              <div className="flex gap-4 justify-center">
                <Badge className="px-6 py-2 text-base bg-[var(--clay-accent)] text-black">Student</Badge>
                <Badge className="px-6 py-2 text-base bg-[var(--clay-card)] text-[var(--clay-text-primary)]">Class Rep</Badge>
                <Badge className="px-6 py-2 text-base bg-[var(--clay-card)] text-[var(--clay-text-primary)]">Lecturer</Badge>
              </div>
            </ClayCard>
          </div>
        </div>
      </div>
    </section>
  );
}
