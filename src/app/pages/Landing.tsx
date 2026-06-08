import { HeroSection } from '@/components/landing/HeroSection';
import { FeatureBlock } from '@/components/landing/FeatureBlock';
import { ClayCard } from '@/components/dashboard/ClayCard';
import { Button } from '@/components/ui/button';

export default function Landing() {
  return (
    <div style={{ backgroundColor: 'var(--clay-canvas)' }}>
      <nav
        className="fixed top-0 left-0 right-0 z-50 mx-auto mt-4 max-w-4xl rounded-full px-8 py-4 flex items-center justify-between"
        style={{
          background: 'var(--glass-background)',
          backdropFilter: 'blur(12px)',
          border: '1px solid var(--glass-border)'
        }}
      >
        <span className="text-xl font-bold text-[var(--clay-text-primary)]">KARMA Campus</span>
        <Button className="rounded-full bg-[var(--clay-accent)] text-black hover:bg-[var(--clay-accent)]/90">
          Request Access
        </Button>
      </nav>

      <HeroSection />

      <FeatureBlock
        headline="Empower the Class Rep. Protect the Lecturer."
        body="Elevate Class Representatives with course-scoped operational powers to handle venue updates, announcements, and resources seamlessly."
        visual={
          <ClayCard className="p-8">
            <div className="space-y-4">
              <div className="flex justify-between items-center">
                <span className="text-[var(--clay-text-primary)] font-medium">View Mode</span>
                <div className="w-16 h-8 rounded-full bg-[var(--clay-accent)] relative">
                  <div className="absolute left-1 top-1 w-6 h-6 rounded-full bg-black" />
                </div>
              </div>
            </div>
          </ClayCard>
        }
      />

      <FeatureBlock
        headline="300 Students. 60 Seconds. Zero Proxies."
        body="Initiate a time-sensitive, rotating QR session directly from the podium. Secured by strict device fingerprinting."
        visual={
          <ClayCard className="p-8">
            <div className="aspect-[9/16] max-w-xs mx-auto bg-[var(--clay-canvas)] rounded-3xl p-6 flex items-center justify-center">
              <div className="w-48 h-48 border-4 border-[var(--clay-accent)] animate-pulse" />
            </div>
          </ClayCard>
        }
        reverse
      />

      <section className="py-24 px-6 bg-[var(--clay-card)]">
        <div className="max-w-6xl mx-auto grid grid-cols-3 gap-12 text-center">
          <div>
            <h3 className="text-5xl font-bold text-[var(--clay-accent)] mb-2">Real-Time</h3>
            <p className="text-[var(--clay-text-muted)]">Server-Sent Events</p>
          </div>
          <div>
            <h3 className="text-5xl font-bold text-[var(--clay-accent)] mb-2">1,000+</h3>
            <p className="text-[var(--clay-text-muted)]">Concurrent Scans</p>
          </div>
          <div>
            <h3 className="text-5xl font-bold text-[var(--clay-accent)] mb-2">PWA Native</h3>
            <p className="text-[var(--clay-text-muted)]">Offline Resilience</p>
          </div>
        </div>
      </section>

      <section className="py-32 px-6">
        <ClayCard className="max-w-4xl mx-auto p-16 text-center">
          <h2 className="text-5xl font-bold text-[var(--clay-text-primary)] mb-8">
            Ready to synchronize your faculty?
          </h2>
          <Button
            size="lg"
            className="rounded-full px-12 py-8 text-xl bg-[var(--clay-accent)] text-black hover:bg-[var(--clay-accent)]/90 clay-hover"
            style={{ boxShadow: 'var(--shadow-clay-combined)' }}
          >
            Initialize Deployment
          </Button>
        </ClayCard>
      </section>

      <footer className="py-16 px-6 border-t border-[var(--clay-text-muted)]/20">
        <div className="max-w-6xl mx-auto grid grid-cols-4 gap-8 text-center">
          <a href="#" className="text-[var(--clay-text-muted)] hover:text-[var(--clay-text-primary)]">System Status</a>
          <a href="#" className="text-[var(--clay-text-muted)] hover:text-[var(--clay-text-primary)]">API Documentation</a>
          <a href="#" className="text-[var(--clay-text-muted)] hover:text-[var(--clay-text-primary)]">Security</a>
          <a href="#" className="text-[var(--clay-text-muted)] hover:text-[var(--clay-text-primary)]">Admin Login</a>
        </div>
        <p className="text-center text-[var(--clay-text-muted)] text-sm mt-8">
          Crafted by KARMA Groups.
        </p>
      </footer>
    </div>
  );
}
