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
