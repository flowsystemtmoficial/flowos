// Dados estruturados (JSON-LD) e corpo formatado dos artigos do site do corretor.
import type { ReactNode } from "react";

export function JsonLd({ data }: { data: Record<string, unknown> }) {
  return (
    <script
      type="application/ld+json"
      // "<" escapado: os textos vêm do cadastro do corretor e não podem fechar o script.
      dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, "\\u003c") }}
    />
  );
}

/** Links [texto](https://…). Só http/https: nada de HTML livre. */
function inline(text: string): ReactNode[] {
  const parts = text.split(/(\[[^\]]+\]\(https?:\/\/[^\s)]+\))/g);
  return parts.map((part, i) => {
    const m = part.match(/^\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)$/);
    return m ? (
      <a key={i} href={m[2]} target="_blank" rel="noopener noreferrer" className="underline" style={{ color: "var(--imob-accent)" }}>
        {m[1]}
      </a>
    ) : (
      part
    );
  });
}

/** Formatação simples: "## subtítulo", "- item de lista", links e parágrafos. */
export function PostBody({ body }: { body: string }) {
  const blocks: ReactNode[] = [];
  let paragraph: string[] = [];
  let items: string[] = [];
  const flush = () => {
    if (paragraph.length) {
      blocks.push(
        <p key={blocks.length} className="whitespace-pre-line leading-relaxed">
          {inline(paragraph.join("\n"))}
        </p>,
      );
      paragraph = [];
    }
    if (items.length) {
      blocks.push(
        <ul key={blocks.length} className="list-disc space-y-1 pl-5 leading-relaxed">
          {items.map((it, i) => (
            <li key={i}>{inline(it)}</li>
          ))}
        </ul>,
      );
      items = [];
    }
  };
  for (const line of body.replace(/\r/g, "").split("\n")) {
    const heading = line.match(/^(#{2,3})\s+(.+)$/);
    const item = line.match(/^\s*[-*]\s+(.+)$/);
    if (heading) {
      flush();
      const Tag = heading[1].length === 2 ? "h2" : "h3";
      blocks.push(
        <Tag key={blocks.length} className={`font-extrabold text-white ${Tag === "h2" ? "pt-2 text-xl" : "text-lg"}`}>
          {heading[2]}
        </Tag>,
      );
    } else if (item) {
      if (paragraph.length) flush();
      items.push(item[1]);
    } else if (!line.trim()) {
      flush();
    } else {
      if (items.length) flush();
      paragraph.push(line);
    }
  }
  flush();
  return <div className="space-y-4">{blocks}</div>;
}
