# Implementation Plan: Ase Student Operations Dashboard & Landing Page

## Context

This project implements a premium university Classroom Management System with two distinct interfaces:

1. **Student Operations Dashboard** - A logged-in student experience replacing traditional folder-based layouts with an action-oriented timeline
2. **SaaS Landing Page** - A marketing site showcasing the system to enterprise clients

Both interfaces share a strict **Dark-Mode Claymorphism** aesthetic: matte, tactile 3D surfaces with complex multi-layered shadows, creating a cinematic, premium feel. The design specifications are highly detailed, including exact shadow parameters, color hex codes, layout dimensions, and interaction states.

**Why this implementation approach**: The existing codebase provides a solid foundation with 45+ shadcn/Radix UI components and OKLch color tokens, but requires extension to support the premium claymorphism effects and dual-interface architecture specified in the brief.

## Critical Files

### New Files to Create
- `src/app/pages/Dashboard.tsx` - Student operations interface
- `src/app/pages/Landing.tsx` - Marketing landing page
- `src/app/components/dashboard/DashboardLayout.tsx` - Dual-column grid layout
- `src/app/components/dashboard/ClayCard.tsx` - Claymorphism card wrapper
- `src/app/components/dashboard/ActionFeedCard.tsx` - Three card variants (Attendance, Venue Change, Deadline)
- `src/app/components/dashboard/LeftNav.tsx` - Sidebar navigation
- `src/app/components/dashboard/TimetablePanel.tsx` - Right panel daily schedule
- `src/app/components/landing/HeroSection.tsx` - Landing hero with tilted mockup
- `src/app/components/landing/FeatureBlock.tsx` - 50/50 split feature sections
- `src/app/components/shared/ClaySection.tsx` - Reusable claymorphism container

### Files to Modify
- `src/styles/theme.css` - Add claymorphism color palette and shadow system
- `src/styles/fonts.css` - Import SF Pro Display / Inter typography
- `src/app/App.tsx` - Add react-router for Dashboard and Landing routes

### Files to Preserve (Reuse As-Is)
- All 45 components in `src/app/components/ui/` - card.tsx, button.tsx, badge.tsx, avatar.tsx, etc.
- `src/app/components/figma/ImageWithFallback.tsx`

## Implementation Strategy

### 1. Theme System Extension (Foundation Layer)

**File: `src/styles/theme.css`**

Add to the existing `.dark` block (after line 78):

```css
.dark {
  /* Existing OKLch tokens remain unchanged... */
  
  /* Claymorphism Color Palette */
  --clay-canvas: #0F172A;
  --clay-card: #1E293B;
  --clay-accent: #38BDF8;
  --clay-text-primary: #F8FAFC;
  --clay-text-muted: #94A3B8;
  --clay-success: #22C55E;
  --clay-warning: #F59E0B;
  
  /* Multi-Layer Shadow System */
  --shadow-clay-drop: 12px 12px 24px rgba(0, 0, 0, 0.4), 
                      -8px -8px 24px rgba(255, 255, 255, 0.02);
  --shadow-clay-inset: inset 2px 2px 6px rgba(255, 255, 255, 0.05), 
                       inset -2px -2px 6px rgba(0, 0, 0, 0.2);
  --shadow-clay-hover: 8px 8px 16px rgba(0, 0, 0, 0.5), 
                       -4px -4px 16px rgba(255, 255, 255, 0.03);
  --shadow-clay-combined: var(--shadow-clay-drop), var(--shadow-clay-inset);
  
  /* Glassmorphism (for Landing navbar) */
  --glass-background: rgba(30, 41, 59, 0.6);
  --glass-border: rgba(255, 255, 255, 0.1);
}
```

Add animation keyframes at the end of the file:

```css
@keyframes pulse-glow {
  0%, 100% { 
    box-shadow: var(--shadow-clay-combined), 0 0 0 rgba(34, 197, 94, 0);
  }
  50% { 
    box-shadow: var(--shadow-clay-combined), 0 0 30px rgba(34, 197, 94, 0.4);
  }
}

@keyframes pulse-amber {
  0%, 100% { 
    box-shadow: var(--shadow-clay-combined), 0 0 0 rgba(245, 158, 11, 0);
  }
  50% { 
    box-shadow: var(--shadow-clay-combined), 0 0 20px rgba(245, 158, 11, 0.5);
  }
}

.animate-pulse-glow {
  animation: pulse-glow 2s ease-in-out infinite;
}

.animate-pulse-amber {
  animation: pulse-amber 1.5s ease-in-out infinite;
}

.clay-hover:hover {
  box-shadow: var(--shadow-clay-hover), var(--shadow-clay-inset);
  transform: translateY(-2px);
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}
```

**Why**: CSS custom properties handle multi-layered shadows better than Tailwind v4 arbitrary values. This approach enables consistent reuse across components and smooth hover state transitions.

**File: `src/styles/fonts.css`**

Replace empty file with:

```css
@import url('https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap');

:root {
  font-family: "Inter", -apple-system, BlinkMacSystemFont, "Segoe UI", "SF Pro Display", sans-serif;
  letter-spacing: -0.02em; /* Tight tracking for headings */
}

h1, h2, h3, h4, h5, h6 {
  font-weight: 600;
  letter-spacing: -0.02em;
}

body {
  line-height: 1.5; /* 150% line height per brief */
}
```

**Why**: SF Pro Display is a system font on macOS; Inter provides the cross-platform fallback. Tight tracking (-0.02em) creates the premium, cinematic feel specified in the brief.

### 2. Routing Architecture

**File: `src/app/App.tsx`**

Replace with:

```tsx
import { BrowserRouter, Routes, Route } from 'react-router';
import Dashboard from './pages/Dashboard';
import Landing from './pages/Landing';

export default function App() {
  return (
    <div className="dark size-full">
      <BrowserRouter>
        <Routes>
          <Route path="/" element={<Dashboard />} />
          <Route path="/landing" element={<Landing />} />
        </Routes>
      </BrowserRouter>
    </div>
  );
}
```

**Why**: Two distinct interfaces require separate routes to prevent layout conflicts and enable independent styling. The `dark` class wrapper activates the claymorphism theme globally.

### 3. Core Dashboard Components

**File: `src/app/components/dashboard/ClayCard.tsx`**

Base claymorphism card wrapper:

```tsx
import { cn } from '@/lib/utils';
import { HTMLAttributes } from 'react';

interface ClayCardProps extends HTMLAttributes<HTMLDivElement> {
  variant?: 'default' | 'pulse-green' | 'pulse-amber';
}

export function ClayCard({ variant = 'default', className, children, ...props }: ClayCardProps) {
  return (
    <div
      className={cn(
        'rounded-[24px] p-6',
        variant === 'default' && 'bg-[var(--clay-card)]',
        variant === 'pulse-green' && 'bg-[var(--clay-card)] animate-pulse-glow',
        variant === 'pulse-amber' && 'bg-[var(--clay-card)] animate-pulse-amber',
        'clay-hover',
        className
      )}
      style={{
        boxShadow: 'var(--shadow-clay-combined)'
      }}
      {...props}
    >
      {children}
    </div>
  );
}
```

**Why**: Wraps the shadow system in a reusable component while leveraging Tailwind for layout utilities. The `variant` prop handles state-driven visual effects (pulsing glow for active attendance).

**File: `src/app/components/dashboard/ActionFeedCard.tsx`**

Three card type variants using compound component pattern:

```tsx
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
```

**Why**: Separate named exports for each card type create clear semantic API. Each variant encapsulates its own visual state (pulsing, border colors) and interaction model (live button, acknowledgement, file upload).

**File: `src/app/components/dashboard/DashboardLayout.tsx`**

Fixed-width three-column grid:

```tsx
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
```

**Why**: Slot-based composition keeps the layout flexible while enforcing the exact 240px + 720px + 320px structure specified. CSS Grid handles the fixed-width columns; Tailwind handles spacing.

**File: `src/app/components/dashboard/LeftNav.tsx`**

Minimalist text logo with navigation links:

```tsx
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
```

**File: `src/app/components/dashboard/TimetablePanel.tsx`**

Vertical timeline with status indicators:

```tsx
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
```

### 4. Dashboard Page Assembly

**File: `src/app/pages/Dashboard.tsx`**

Compose the full student operations interface:

```tsx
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
```

### 5. Landing Page Components

**File: `src/app/components/landing/HeroSection.tsx`**

```tsx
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
```

**File: `src/app/components/landing/FeatureBlock.tsx`**

```tsx
import { ReactNode } from 'react';

interface FeatureBlockProps {
  headline: string;
  body: string;
  visual: ReactNode;
  reverse?: boolean;
}

export function FeatureBlock({ headline, body, visual, reverse = false }: FeatureBlockProps) {
  return (
    <section className="py-24 px-6">
      <div className={`max-w-6xl mx-auto grid grid-cols-2 gap-16 items-center ${
        reverse ? 'direction-rtl' : ''
      }`}>
        <div className={reverse ? 'order-2' : 'order-1'}>
          <h2 className="text-4xl font-bold text-[var(--clay-text-primary)] mb-4">
            {headline}
          </h2>
          <p className="text-lg text-[var(--clay-text-muted)] leading-relaxed">
            {body}
          </p>
        </div>
        
        <div className={reverse ? 'order-1' : 'order-2'}>
          {visual}
        </div>
      </div>
    </section>
  );
}
```

**File: `src/app/pages/Landing.tsx`**

```tsx
import { HeroSection } from '@/components/landing/HeroSection';
import { FeatureBlock } from '@/components/landing/FeatureBlock';
import { ClayCard } from '@/components/dashboard/ClayCard';
import { Button } from '@/components/ui/button';

export default function Landing() {
  return (
    <div style={{ backgroundColor: 'var(--clay-canvas)' }}>
      {/* Glassmorphic Navbar */}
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

      {/* Trust Banner */}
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

      {/* Final CTA */}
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

      {/* Footer */}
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
```

## Verification & Testing

After implementation:

1. **Visual Verification**:
   - Navigate to `/` in the browser - Dashboard should display with three-column layout
   - Navigate to `/landing` - Marketing page should display with hero, features, CTA
   - Confirm claymorphism shadows are visible on all cards
   - Verify pulsing green glow on AttendanceCard
   - Verify amber pulsing on VenueChangeCard

2. **Interaction Testing**:
   - Hover over cards - shadows should tighten (hover state working)
   - Click "Scan to Log Presence" button - circular countdown animation visible
   - Test scroll behavior - center feed scrolls independently, sidebars remain sticky
   - Click filter pills - active state highlights with cyan background

3. **Responsive Check**:
   - Desktop at 1440x900 - layout maintains fixed column widths
   - Landing page sections maintain 50/50 split in feature blocks

4. **Typography & Spacing**:
   - Confirm Inter font loads (check Network tab)
   - Verify tight letter-spacing on headings (-0.02em)
   - Confirm massive vertical spacing on Landing (120px+ padding)

## Trade-offs & Decisions

1. **CSS Custom Properties vs. Tailwind Utilities for Shadows**:
   - **Decision**: Use CSS custom properties
   - **Why**: Tailwind v4 doesn't natively support multi-layered shadow arrays in arbitrary syntax. Custom properties provide cleaner reuse and smoother animation transitions.

2. **Separate Routes vs. Single Page**:
   - **Decision**: Two routes (`/` Dashboard, `/landing` Marketing)
   - **Why**: The brief specifies two distinct interfaces with different layout paradigms. Separation prevents CSS conflicts and enables future independent evolution.

3. **Component-Level Styles vs. Global Utilities**:
   - **Decision**: Hybrid approach - global shadow variables, component-specific animation classes
   - **Why**: Shadows reuse across many components (global). Pulsing animations are context-specific (component-level).

4. **Fixed-Width Grid vs. Responsive Flexbox**:
   - **Decision**: CSS Grid with fixed columns (240px, 1fr, 320px)
   - **Why**: Brief specifies exact desktop dimensions (1440x900). The interface is optimized for this viewport, not mobile-first responsive.

5. **Reusing Existing shadcn Components vs. Custom Build**:
   - **Decision**: Reuse Button, Card, Badge, Avatar components
   - **Why**: The existing component library is production-ready. Override styling via `className` props rather than rebuilding primitives.

## Next Steps

After initial implementation:
1. Add mobile viewport (393x852) responsive variant if required
2. Implement actual QR scanner integration for AttendanceCard
3. Add file upload logic to DeadlineCard dropzone
4. Integrate real-time data sources (Server-Sent Events for live updates)
5. Build out remaining pages (My Courses, Timetable, Community Vault, Settings)
