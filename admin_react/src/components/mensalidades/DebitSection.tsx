import type { ReactNode } from "react";

type Props = {
  title: string;
  count?: number;
  children: ReactNode;
  emptyMessage?: string;
  isEmpty?: boolean;
};

export function DebitSection({ title, count, children, emptyMessage, isEmpty }: Props) {
  const heading = count !== undefined ? `${title} (${count})` : title;

  return (
    <section className="space-y-3">
      <h2 className="text-sm font-bold text-foreground">{heading}</h2>
      {isEmpty ? <p className="text-sm text-muted-foreground py-4">{emptyMessage}</p> : children}
    </section>
  );
}
