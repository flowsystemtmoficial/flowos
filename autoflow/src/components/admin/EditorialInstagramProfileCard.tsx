import React, { useEffect, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Instagram, ChevronDown, Loader2, Save } from "lucide-react";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { Label } from "@/components/ui/label";
import { Button } from "@/components/ui/button";
import {
  Collapsible,
  CollapsibleContent,
  CollapsibleTrigger,
} from "@/components/ui/collapsible";
import { cn } from "@/lib/utils";
import { toast } from "@/lib/notify";

export type EditorialInstagramProfileForm = {
  instagramUsername: string;
  bio: string;
  followersCount: number;
  highlightsText: string;
};

export const emptyInstagramProfileForm = (): EditorialInstagramProfileForm => ({
  instagramUsername: "",
  bio: "",
  followersCount: 0,
  highlightsText: "",
});

type Props = {
  token?: string;
  adminPassword?: string;
  onProfileChange?: (profile: EditorialInstagramProfileForm | null) => void;
};

export function EditorialInstagramProfileCard({
  token,
  adminPassword,
  onProfileChange,
}: Props) {
  const [open, setOpen] = useState(true);
  const [form, setForm] = useState<EditorialInstagramProfileForm>(emptyInstagramProfileForm);
  const [saving, setSaving] = useState(false);

  const canQuery = !!token || !!adminPassword;
  const saved = useQuery(
    api.editorialCalendar.getInstagramProfile,
    canQuery ? { token, adminPassword } : "skip",
  );
  const upsertProfile = useMutation(api.editorialCalendar.upsertInstagramProfile);

  useEffect(() => {
    if (saved === undefined) return;
    if (saved === null) {
      setForm(emptyInstagramProfileForm());
      onProfileChange?.(null);
      return;
    }
    const next: EditorialInstagramProfileForm = {
      instagramUsername: saved.instagramUsername,
      bio: saved.bio,
      followersCount: saved.followersCount,
      highlightsText: (saved.highlights ?? []).join("\n"),
    };
    setForm(next);
    onProfileChange?.(next);
  }, [saved, onProfileChange]);

  const handleSave = async () => {
    if (!canQuery) return;
    setSaving(true);
    try {
      const highlights = form.highlightsText
        .split("\n")
        .map((line) => line.trim())
        .filter(Boolean);
      await upsertProfile({
        token,
        adminPassword,
        instagramUsername: form.instagramUsername.trim() || undefined,
        bio: form.bio.trim() || undefined,
        followersCount: Math.max(0, form.followersCount || 0),
        highlights: highlights.length > 0 ? highlights : undefined,
      });
      onProfileChange?.(form);
      toast.success("Perfil do Instagram salvo.");
    } catch {
      toast.error("Erro ao salvar perfil do Instagram.");
    } finally {
      setSaving(false);
    }
  };

  const update = (patch: Partial<EditorialInstagramProfileForm>) => {
    setForm((prev) => {
      const next = { ...prev, ...patch };
      onProfileChange?.(next);
      return next;
    });
  };

  return (
    <Collapsible open={open} onOpenChange={setOpen}>
      <Card className="bg-[#141820] border-[#2A2F36] rounded-2xl overflow-hidden shadow-lg print:hidden">
        <CollapsibleTrigger asChild>
          <button
            type="button"
            className="w-full text-left px-6 py-4 flex items-center justify-between gap-4 hover:bg-[#0B0D0F]/40 transition-colors"
          >
            <div className="flex items-center gap-3">
              <div className="p-2 rounded-xl bg-pink-500/10 border border-pink-500/20">
                <Instagram className="h-5 w-5 text-pink-500" />
              </div>
              <div>
                <CardTitle className="text-sm font-black uppercase tracking-widest text-white">
                  Perfil do Instagram
                </CardTitle>
                <p className="text-[10px] text-[#5A6070] font-medium mt-0.5">
                  Nome, seguidores, bio e destaques — incluídos na exportação Mentor IA
                </p>
              </div>
            </div>
            <ChevronDown
              className={cn(
                "h-5 w-5 text-[#5A6070] transition-transform",
                open && "rotate-180",
              )}
            />
          </button>
        </CollapsibleTrigger>
        <CollapsibleContent>
          <CardContent className="pt-0 pb-6 px-6 space-y-4 border-t border-[#2A2F36]">
            {saved === undefined ? (
              <div className="flex items-center gap-2 py-6 text-[#5A6070]">
                <Loader2 className="h-4 w-4 animate-spin" />
                <span className="text-xs font-bold uppercase">Carregando perfil...</span>
              </div>
            ) : (
              <>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <div className="space-y-2">
                    <Label className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                      Nome / @ do Instagram
                    </Label>
                    <Input
                      placeholder="fightflow_ct"
                      value={form.instagramUsername}
                      onChange={(e) => update({ instagramUsername: e.target.value })}
                      className="h-11 bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold"
                    />
                  </div>
                  <div className="space-y-2">
                    <Label className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                      Seguidores atuais
                    </Label>
                    <Input
                      type="number"
                      min={0}
                      value={form.followersCount}
                      onChange={(e) =>
                        update({
                          followersCount: Math.max(0, parseInt(e.target.value, 10) || 0),
                        })
                      }
                      className="h-11 bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold"
                    />
                  </div>
                </div>
                <div className="space-y-2">
                  <Label className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                    Bio
                  </Label>
                  <Textarea
                    placeholder="Texto da bio do perfil..."
                    value={form.bio}
                    onChange={(e) => update({ bio: e.target.value })}
                    className="min-h-[80px] bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold resize-none rounded-xl"
                  />
                </div>
                <div className="space-y-2">
                  <Label className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                    Destaques (um por linha)
                  </Label>
                  <Textarea
                    placeholder={"Treinos\nPlanos\nDepoimentos"}
                    value={form.highlightsText}
                    onChange={(e) => update({ highlightsText: e.target.value })}
                    className="min-h-[100px] bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold resize-none rounded-xl"
                  />
                </div>
                <Button
                  type="button"
                  onClick={() => void handleSave()}
                  disabled={saving}
                  className="bg-gradient-gold hover:brightness-110 font-black uppercase text-xs h-10"
                >
                  {saving ? (
                    <Loader2 className="h-4 w-4 mr-2 animate-spin" />
                  ) : (
                    <Save className="h-4 w-4 mr-2" />
                  )}
                  Salvar perfil
                </Button>
              </>
            )}
          </CardContent>
        </CollapsibleContent>
      </Card>
    </Collapsible>
  );
}

export function instagramProfileToExport(
  form: EditorialInstagramProfileForm | null,
) {
  if (!form) return null;
  const highlights = form.highlightsText
    .split("\n")
    .map((line) => line.trim())
    .filter(Boolean);
  const hasData =
    form.instagramUsername.trim() ||
    form.bio.trim() ||
    form.followersCount > 0 ||
    highlights.length > 0;
  if (!hasData) return null;

  return {
    instagramUsername: form.instagramUsername.trim().replace(/^@/, ""),
    bio: form.bio.trim(),
    followersCount: form.followersCount,
    highlights,
  };
}
