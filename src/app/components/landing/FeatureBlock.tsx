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
