"use client";

// Painéis "Blog" e "Medição" do estúdio do site (SiteStudio).
import { Eye, Newspaper, Plus } from "lucide-react";
import { useState } from "react";
import { useAction, useImob } from "@/lib/imob-app/queries";
import { ImageField } from "./BrandForm";
import { Btn, Card, Empty, Field, Modal, Pill, QueryState, Select, inputClass } from "./ui";

type Post = { _id?: string; slug?: string; kind: string; title: string; excerpt?: string | null; body: string; coverUrl?: string | null; published: boolean };
const BLANK: Post = { kind: "post", title: "", excerpt: "", body: "", coverUrl: "", published: true };

export function Blog({ onView }: { onView: (slug: string) => void }) {
  const posts = useImob<Post[]>("listPosts");
  const { save } = useAction();
  const [editing, setEditing] = useState<Post | null>(null);
  return (
    <div className="space-y-3">
      <Btn className="w-full" onClick={() => setEditing(BLANK)}><Plus className="size-4" /> Novo artigo</Btn>
      <QueryState q={posts} />
      {posts.data?.length === 0 && <Empty>Nenhum artigo ou lançamento ainda.</Empty>}
      {posts.data?.map((p) => (
        <Card key={p._id} className="overflow-hidden p-0">
          {p.coverUrl ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={p.coverUrl} alt="" className="h-32 w-full object-cover" />
          ) : (
            <div className="flex h-20 items-center justify-center bg-muted text-muted-foreground"><Newspaper className="size-6" /></div>
          )}
          <div className="space-y-2 p-3">
            <p className="text-sm font-semibold">{p.title}</p>
            <div className="flex gap-1.5">
              <Pill>{p.kind === "launch" ? "Lançamento" : "Artigo"}</Pill>
              <Pill color={p.published ? "#34D399" : "#94A3B8"}>{p.published ? "No ar" : "Rascunho"}</Pill>
            </div>
            <div className="flex flex-wrap gap-2">
              {p.published && p.slug && <Btn variant="ghost" onClick={() => onView(p.slug!)}><Eye className="size-4" /> Ver</Btn>}
              <Btn variant="ghost" onClick={() => setEditing(p)}>Editar</Btn>
              <Btn variant="danger" onClick={() => confirm(`Excluir "${p.title}"?`) && void save("deletePost", { id: p._id }, "Excluído")}>Excluir</Btn>
            </div>
          </div>
        </Card>
      ))}
      {editing && <PostForm post={editing} onClose={() => setEditing(null)} />}
    </div>
  );
}

export function Tracking() {
  const tracking = useImob<{ gaId: string | null; pixelId: string | null }>("getTracking");
  if (!tracking.data) return <QueryState q={tracking} />;
  return <TrackingForm initial={tracking.data} />;
}

function TrackingForm({ initial }: { initial: { gaId: string | null; pixelId: string | null } }) {
  const { busy, save } = useAction();
  const [gaId, setGa] = useState(initial.gaId ?? "");
  const [pixelId, setPixel] = useState(initial.pixelId ?? "");
  const status = (label: string, on: boolean) => <Pill color={on ? "#34D399" : "#94A3B8"}>{label} {on ? "ligado" : "desligado"}</Pill>;
  return (
    <Card className="space-y-3">
      <div className="flex flex-wrap gap-1.5">
        {status("Google Analytics", !!initial.gaId)}
        {status("Pixel da Meta", !!initial.pixelId)}
      </div>
      <Field label="Google Analytics (G-XXXXXXX)"><input className={inputClass} value={gaId} onChange={(e) => setGa(e.target.value)} /></Field>
      <Field label="Pixel da Meta (somente números)"><input className={inputClass} value={pixelId} onChange={(e) => setPixel(e.target.value)} /></Field>
      <Btn loading={busy} onClick={() => void save("saveTracking", { gaId, pixelId }, "Medição salva")}>Salvar</Btn>
    </Card>
  );
}

function PostForm({ post, onClose }: { post: Post; onClose: () => void }) {
  const { busy, save } = useAction();
  const [f, setF] = useState(post);
  return (
    <Modal open onClose={onClose} title={post._id ? "Editar artigo" : "Novo artigo"} wide>
      <form className="space-y-3" onSubmit={async (e) => {
        e.preventDefault();
        if (await save("savePost", { ...f, id: f._id }, "Salvo")) onClose();
      }}>
        <Field label="Tipo"><Select options={{ post: "Artigo", launch: "Lançamento" }} value={f.kind} onChange={(e) => setF({ ...f, kind: e.target.value })} /></Field>
        <Field label="Título"><input className={inputClass} value={f.title} onChange={(e) => setF({ ...f, title: e.target.value })} required /></Field>
        <Field label="Resumo"><input className={inputClass} maxLength={300} value={f.excerpt ?? ""} onChange={(e) => setF({ ...f, excerpt: e.target.value })} /></Field>
        <Field label="Texto"><textarea className={inputClass} rows={10} value={f.body} onChange={(e) => setF({ ...f, body: e.target.value })} required /></Field>
        <ImageField label="Capa" value={f.coverUrl ?? ""} onChange={(coverUrl) => setF((old) => ({ ...old, coverUrl }))} />
        <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={f.published} onChange={(e) => setF({ ...f, published: e.target.checked })} /> Publicado</label>
        <Btn type="submit" loading={busy} className="w-full">Salvar</Btn>
      </form>
    </Modal>
  );
}
