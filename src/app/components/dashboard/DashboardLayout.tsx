import { ReactNode } from 'react';

interface DashboardLayoutProps {
  leftNav: ReactNode;
  centerFeed: ReactNode;
  rightTimetable: ReactNode;
}

export function DashboardLayout({ leftNav, centerFeed, rightTimetable }: DashboardLayoutProps) {
  return (
    <div
      className="h-screen overflow-hidden"
      style={{ backgroundColor: 'var(--clay-canvas)' }}
    >
      <div
        className="grid h-full gap-6 p-6 mx-auto"
        style={{
          gridTemplateColumns: '240px 1fr 320px',
          maxWidth: '1440px'
        }}
      >
        <aside className="overflow-y-auto">
          {leftNav}
        </aside>

        <main className="overflow-y-auto">
          {centerFeed}
        </main>

        <aside className="overflow-y-auto">
          {rightTimetable}
        </aside>
      </div>
    </div>
  );
}
