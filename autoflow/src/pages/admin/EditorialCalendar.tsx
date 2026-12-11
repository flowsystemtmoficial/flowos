// @ts-nocheck
import React, { useState, useMemo, useRef } from "react";
import { 
  Plus, 
  ChevronLeft, 
  ChevronRight, 
  Calendar as CalendarIcon, 
  Search, 
  Filter, 
  MoreVertical, 
  Copy, 
  Trash2, 
  Edit, 
  Download,
  MoreHorizontal,
  Image as ImageIcon,
  Video,
  Instagram,
  Heart,
  MessageCircle,
  Send,
  Bookmark,
  Eye,
  CheckCircle2,
  Clock,
  AlertCircle,
  FileText,
  Sparkles,
  FileJson,
  Clapperboard,
} from "lucide-react";
import { 
  format, 
  addMonths, 
  subMonths, 
  startOfMonth, 
  endOfMonth, 
  startOfWeek, 
  endOfWeek, 
  eachDayOfInterval, 
  isSameMonth, 
  isSameDay, 
  addDays, 
  subDays,
  startOfDay,
  endOfDay,
  eachHourOfInterval,
  isToday
} from "date-fns";
import { ptBR } from "date-fns/locale";

import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { 
  Dialog, 
  DialogContent, 
  DialogHeader, 
  DialogTitle, 
  DialogTrigger,
  DialogFooter
} from "@/components/ui/dialog";
import { 
  Select, 
  SelectContent, 
  SelectItem, 
  SelectTrigger, 
  SelectValue 
} from "@/components/ui/select";
import { Badge } from "@/components/ui/badge";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { 
  DropdownMenu, 
  DropdownMenuContent, 
  DropdownMenuItem, 
  DropdownMenuTrigger 
} from "@/components/ui/dropdown-menu";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { toast } from "@/lib/notify";
import { ScrollArea } from "@/components/ui/scroll-area";
import { Switch } from "@/components/ui/switch";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { cn } from "@/lib/utils";
import { zodResolver } from "@hookform/resolvers/zod";
import { useForm, type FieldErrors } from "react-hook-form";
import * as z from "zod";
import { Form, FormControl, FormField, FormItem, FormLabel, FormMessage } from "@/components/ui/form";
import { Loader2 } from "lucide-react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import {
  buildEditorialCalendarExport,
  buildEditorialMentorReportMarkdown,
  downloadEditorialJson,
} from "@/lib/editorialCalendarExport";
import {
  EditorialInstagramProfileCard,
  instagramProfileToExport,
  type EditorialInstagramProfileForm,
} from "@/components/admin/EditorialInstagramProfileCard";
import {
  POST_TYPES,
  POST_TYPE_LABELS,
  POST_TYPE_ICONS,
  inferPostTypeFromMedia,
  defaultMediaTypeForPostType,
  normalizeMediaForPostType,
  type EditorialPostType,
} from "@/lib/editorialPostTypes";
import { buildReelScriptTemplate } from "@/lib/editorialReelScriptTemplate";

// Types
type PostStatus = "draft" | "scheduled" | "published" | "error";

interface Post {
  id: string;
  _id?: Id<"editorialPosts">;
  title: string;
  caption: string;
  hashtags: string;
  mediaUrls: string[];
  mediaType: "image" | "video";
  postType: EditorialPostType;
  script: string;
  scheduledAt: Date;
  status: PostStatus;
  campaign?: string;
  isPosted: boolean;
  views: number;
  likes: number;
  comments: number;
  instagramMediaId?: string;
}

const postSchema = z
  .object({
    title: z.string().min(1, "O título é obrigatório"),
    caption: z.string().min(1, "A legenda é obrigatória"),
    hashtags: z.string().optional(),
    scheduledDate: z.string().min(1, "A data é obrigatória"),
    scheduledTime: z.string().min(1, "O horário é obrigatório"),
    status: z.enum(["draft", "scheduled", "published", "error"]),
    campaign: z.string().optional(),
    postType: z.enum(["feed_photo", "carousel", "reel", "story"]),
    script: z.string().optional(),
    mediaType: z.enum(["image", "video"]),
    mediaUrls: z.array(z.string()).min(1, "Adicione pelo menos uma mídia"),
    isPosted: z.boolean().optional(),
    views: z.coerce.number().min(0).optional(),
    likes: z.coerce.number().min(0).optional(),
    comments: z.coerce.number().min(0).optional(),
    instagramMediaId: z.string().optional(),
  })
  .superRefine((data, ctx) => {
    if (data.postType === "reel" && !data.script?.trim()) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: "O roteiro é obrigatório para posts do tipo Reels",
        path: ["script"],
      });
    }
  });

type PostFormValues = z.infer<typeof postSchema>;

const FORM_TAB_BY_FIELD: Record<string, string> = {
  scheduledDate: "schedule",
  scheduledTime: "schedule",
  status: "schedule",
  campaign: "schedule",
  script: "script",
  isPosted: "performance",
  views: "performance",
  likes: "performance",
  comments: "performance",
  instagramMediaId: "performance",
};

function tabForValidationField(field: string): string {
  return FORM_TAB_BY_FIELD[field] ?? "content";
}

function getFirstValidationError(
  errors: FieldErrors<PostFormValues>,
): { field: string; message: string } | null {
  for (const [field, error] of Object.entries(errors)) {
    if (error?.message) {
      return { field, message: String(error.message) };
    }
  }
  return null;
}

const statusColors: Record<PostStatus, string> = {
  draft: "bg-slate-600",
  scheduled: "bg-amber-500",
  published: "bg-emerald-600",
  error: "bg-rose-600",
};

const statusIcons: Record<PostStatus, React.ReactNode> = {
  draft: <FileText className="h-3 w-3" />,
  scheduled: <Clock className="h-3 w-3" />,
  published: <CheckCircle2 className="h-3 w-3" />,
  error: <AlertCircle className="h-3 w-3" />,
};

const statusLabels: Record<PostStatus, string> = {
  draft: "Rascunho",
  scheduled: "Agendado",
  published: "Publicado",
  error: "Erro",
};

export default function EditorialCalendar() {
  const [currentDate, setCurrentDate] = useState(new Date());
  const [view, setView] = useState<"month" | "week" | "day" | "list">("month");
  const [searchTerm, setSearchTerm] = useState("");
  const [statusFilter, setStatusFilter] = useState<string>("all");
  const [postTypeFilter, setPostTypeFilter] = useState<string>("all");
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [selectedPost, setSelectedPost] = useState<Post | null>(null);
  
  const [isLoading, setIsLoading] = useState(false);
  const [isMigrating, setIsMigrating] = useState(false);
  const [localPostsToMigrate, setLocalPostsToMigrate] = useState<any[]>([]);
  const [instagramProfileForm, setInstagramProfileForm] =
    useState<EditorialInstagramProfileForm | null>(null);

  const { token } = useAuth();
  const { isAdminAuthenticated, adminPassword: adminSessionToken } = useAdminAuth();
  // Credencial = token de sessão admin (vem do login), nunca uma senha fixa no código.
  const adminPassword = adminSessionToken ?? "";
  
  // Convex Hooks
  const convexPosts = useQuery(api.editorialCalendar.list, 
    isAdminAuthenticated ? { adminPassword } : (token ? { token } : "skip" as any)
  ) || [];
  const createPostMutation = useMutation(api.editorialCalendar.create);
  const updatePostMutation = useMutation(api.editorialCalendar.update);
  const patchPostMutation = useMutation(api.editorialCalendar.patchPost);
  const removePostMutation = useMutation(api.editorialCalendar.remove);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  // Check for local data on mount
  React.useEffect(() => {
    const saved = localStorage.getItem("editorial_posts");
    console.log("Checking local storage for 'editorial_posts'...", saved ? "Found" : "Not found");
    if (saved) {
      try {
        const parsed = JSON.parse(saved);
        console.log("Parsed local posts:", parsed.length);
        if (Array.isArray(parsed) && parsed.length > 0) {
          setLocalPostsToMigrate(parsed);
        }
      } catch (e) {
        console.error("Erro ao ler dados locais", e);
      }
    }
  }, []);

  const handleMigrateData = async () => {
    const canMigrate = isAdminAuthenticated || !!token;
    console.log("handleMigrateData called. Can migrate:", canMigrate, "Posts count:", localPostsToMigrate.length);
    
    if (localPostsToMigrate.length === 0 || !canMigrate) {
      if (!canMigrate) toast.error("Você precisa estar logado para migrar os dados.");
      return;
    }
    
    setIsMigrating(true);
    const toastId = toast.loading(`Migrando ${localPostsToMigrate.length} posts para o servidor...`);
    
    try {
      for (const [index, post] of localPostsToMigrate.entries()) {
        console.log(`Migrating post ${index + 1}/${localPostsToMigrate.length}:`, post.title);
        // Garantir que mediaType seja válido e mediaUrls seja um array
        const mediaType = (post.mediaType === "video" || post.mediaType === "image") 
          ? post.mediaType 
          : "image";
        
        const mediaUrls = Array.isArray(post.mediaUrls) ? post.mediaUrls : [];
        
        if (mediaUrls.length === 0) {
          mediaUrls.push("https://images.unsplash.com/photo-1517836357463-d25dfeac3438?w=800&q=80");
        }

        await createPostMutation({
          token: token || undefined,
          adminPassword: isAdminAuthenticated ? adminPassword : undefined,
          title: post.title || "Sem título",
          caption: post.caption || "",
          hashtags: post.hashtags || "",
          mediaUrls: mediaUrls,
          mediaType: mediaType,
          scheduledAt: new Date(post.scheduledAt || Date.now()).getTime(),
          status: (["draft", "scheduled", "published", "error"].includes(post.status)) 
            ? post.status 
            : "draft",
          campaign: post.campaign || undefined
        });
      }
      
      console.log("Migration successful. Removing 'editorial_posts' from localStorage.");
      localStorage.removeItem("editorial_posts");
      setLocalPostsToMigrate([]);
      toast.success("Migração concluída com sucesso!", { id: toastId });
    } catch (error: any) {
      console.error("Migration error detail:", error);
      toast.error(`Erro durante a migração: ${error.message || "Erro desconhecido"}`, { id: toastId });
    } finally {
      setIsMigrating(false);
    }
  };

  const posts = useMemo(() => {
    return convexPosts.map((p) => {
      const mediaType = p.mediaType as "image" | "video";
      const postType = inferPostTypeFromMedia(
        mediaType,
        p.postType as EditorialPostType | undefined,
      );
      return {
        ...p,
        id: p._id,
        scheduledAt: new Date(p.scheduledAt),
        hashtags: p.hashtags || "",
        postType,
        script: p.script || "",
        isPosted: p.isPosted ?? false,
        views: p.views ?? 0,
        likes: p.likes ?? 0,
        comments: p.comments ?? 0,
        instagramMediaId: p.instagramMediaId,
      };
    }) as Post[];
  }, [convexPosts]);

  // Actions
  const handleSavePost = async (
    values: PostFormValues,
    pendingMediaFiles?: Map<string, File>,
    postId?: Id<"editorialPosts">,
    options?: { silent?: boolean },
  ): Promise<{ id: Id<"editorialPosts">; mediaUrls: string[] } | null> => {
    if (!token && !isAdminAuthenticated) {
      if (!options?.silent) {
        toast.error("Você precisa estar logado para salvar o post.");
      }
      return null;
    }
    setIsLoading(true);
    
    const scheduledAt = new Date(`${values.scheduledDate}T${values.scheduledTime}`).getTime();
    const mediaType = normalizeMediaForPostType(values.postType, values.mediaType);
    const script = values.script?.trim() || undefined;
    const targetId = postId ?? selectedPost?._id;

    try {
      const finalMediaUrls = await Promise.all(values.mediaUrls.map(async (url) => {
        if (url.startsWith("blob:")) {
          const file = pendingMediaFiles?.get(url);
          if (!file) {
            throw new Error("Arquivo de mídia não encontrado. Selecione novamente.");
          }

          const uploadUrl = await generateUploadUrl({
            token: token || undefined,
            adminPassword: isAdminAuthenticated ? adminPassword : undefined,
          });

          const result = await fetch(uploadUrl, {
            method: "POST",
            headers: { "Content-Type": file.type || "application/octet-stream" },
            body: file,
          });

          if (!result.ok) {
            throw new Error("Falha no upload da mídia");
          }

          const { storageId } = await result.json();
          return storageId;
        }
        return url;
      }));

      if (targetId) {
        await updatePostMutation({
          token: token || undefined,
          adminPassword: isAdminAuthenticated ? adminPassword : undefined,
          id: targetId,
          title: values.title,
          caption: values.caption,
          hashtags: values.hashtags,
          scheduledAt,
          status: values.status,
          campaign: values.campaign,
          postType: values.postType,
          script,
          mediaType,
          mediaUrls: finalMediaUrls,
          isPosted: values.isPosted,
          views: values.views,
          likes: values.likes,
          comments: values.comments,
          instagramMediaId: values.instagramMediaId?.trim() || undefined,
        });
        if (!options?.silent) {
          toast.success("Post atualizado com sucesso!");
        }
        return { id: targetId, mediaUrls: finalMediaUrls };
      }

      const newId = await createPostMutation({
        token: token || undefined,
        adminPassword: isAdminAuthenticated ? adminPassword : undefined,
        title: values.title,
        caption: values.caption,
        hashtags: values.hashtags,
        mediaUrls: finalMediaUrls,
        mediaType,
        postType: values.postType,
        script,
        scheduledAt,
        status: values.status,
        campaign: values.campaign,
        isPosted: values.isPosted ?? false,
        views: values.views,
        likes: values.likes,
        comments: values.comments,
        instagramMediaId: values.instagramMediaId?.trim() || undefined,
      });
      if (!options?.silent) {
        toast.success("Post agendado com sucesso!");
      }
      return { id: newId, mediaUrls: finalMediaUrls };
    } catch (error) {
      console.error(error);
      if (!options?.silent) {
        toast.error("Erro ao salvar o post.");
      }
      throw error;
    } finally {
      setIsLoading(false);
    }
  };

  const handleDeletePost = async (id: string) => {
    if (!token && !isAdminAuthenticated) return;
    if (confirm("Tem certeza que deseja excluir este post?")) {
      try {
        await removePostMutation({ 
          token: token || undefined, 
          adminPassword: isAdminAuthenticated ? adminPassword : undefined,
          id: id as Id<"editorialPosts"> 
        });
        toast.success("Post excluído com sucesso!");
        setIsModalOpen(false);
        setSelectedPost(null);
      } catch (error) {
        toast.error("Erro ao excluir o post.");
      }
    }
  };

  const handleDuplicatePost = async (post: Post) => {
    if (!token && !isAdminAuthenticated) return;
    try {
      await createPostMutation({
        token: token || undefined,
        adminPassword: isAdminAuthenticated ? adminPassword : undefined,
        title: `${post.title} (Cópia)`,
        caption: post.caption,
        hashtags: post.hashtags,
        mediaUrls: post.mediaUrls,
        mediaType: post.mediaType,
        scheduledAt: addDays(post.scheduledAt, 1).getTime(),
        status: "draft",
        campaign: post.campaign,
        postType: post.postType,
        script: post.script || undefined,
        isPosted: false,
        views: post.views,
        likes: post.likes,
        comments: post.comments,
      });
      toast.success("Post duplicado com sucesso!");
    } catch (error) {
      toast.error("Erro ao duplicar o post.");
    }
  };

  const handleReschedule = async (postId: string, newDate: Date) => {
    if (!token && !isAdminAuthenticated) return;
    const post = posts.find(p => p.id === postId);
    if (!post?._id) return;

    const updatedDate = new Date(newDate);
    updatedDate.setHours(post.scheduledAt.getHours());
    updatedDate.setMinutes(post.scheduledAt.getMinutes());

    try {
      await updatePostMutation({
        token: token || undefined,
        adminPassword: isAdminAuthenticated ? adminPassword : undefined,
        id: post._id,
        title: post.title,
        caption: post.caption,
        hashtags: post.hashtags,
        scheduledAt: updatedDate.getTime(),
        status: post.status,
        campaign: post.campaign,
        postType: post.postType,
        script: post.script || undefined,
        mediaType: post.mediaType,
        mediaUrls: post.mediaUrls,
        isPosted: post.isPosted,
        views: post.views,
        likes: post.likes,
        comments: post.comments,
        instagramMediaId: post.instagramMediaId,
      });
      toast.success("Post reagendado com sucesso!");
    } catch (error) {
      toast.error("Erro ao reagendar o post.");
    }
  };

  const handleExportPDF = () => {
    window.print();
  };

  const buildExportPayload = () =>
    buildEditorialCalendarExport(
      filteredPosts.map((p) => ({
        title: p.title,
        caption: p.caption,
        hashtags: p.hashtags,
        scheduledAt: p.scheduledAt,
        status: p.status,
        statusLabel: statusLabels[p.status],
        isPosted: p.isPosted,
        views: p.views,
        likes: p.likes,
        comments: p.comments,
        campaign: p.campaign,
        postType: p.postType,
        postTypeLabel: POST_TYPE_LABELS[p.postType],
        script: p.script,
        mediaType: p.mediaType,
        instagramMediaId: p.instagramMediaId,
      })),
      { searchTerm, statusFilter, postTypeFilter },
      instagramProfileToExport(instagramProfileForm),
    );

  const canExportReport = () => {
    const hasPosts = filteredPosts.length > 0;
    const hasProfile = instagramProfileToExport(instagramProfileForm) !== null;
    return hasPosts || hasProfile;
  };

  const handleExportForMentorIA = async () => {
    if (!canExportReport()) {
      toast.error(
        "Preencha o perfil do Instagram ou tenha posts no calendário para exportar.",
      );
      return;
    }
    const report = buildEditorialMentorReportMarkdown(buildExportPayload());
    try {
      await navigator.clipboard.writeText(report);
      toast.success("Relatório copiado! Cole no Mentor IA para analisar.");
    } catch {
      toast.error("Não foi possível copiar. Tente exportar o JSON.");
    }
  };

  const handleExportJson = () => {
    if (!canExportReport()) {
      toast.error(
        "Preencha o perfil do Instagram ou tenha posts no calendário para exportar.",
      );
      return;
    }
    downloadEditorialJson(buildExportPayload());
    toast.success("JSON do calendário editorial baixado.");
  };

  // Drag and Drop
  const onDragStart = (e: React.DragEvent, postId: string) => {
    e.dataTransfer.setData("postId", postId);
  };

  const onDrop = (e: React.DragEvent, date: Date) => {
    e.preventDefault();
    const postId = e.dataTransfer.getData("postId");
    handleReschedule(postId, date);
  };

  const onDragOver = (e: React.DragEvent) => {
    e.preventDefault();
  };

  // Calendar Helpers
  const nextPeriod = () => {
    if (view === "month") setCurrentDate(addMonths(currentDate, 1));
    else if (view === "week") setCurrentDate(addDays(currentDate, 7));
    else setCurrentDate(addDays(currentDate, 1));
  };

  const prevPeriod = () => {
    if (view === "month") setCurrentDate(subMonths(currentDate, 1));
    else if (view === "week") setCurrentDate(subDays(currentDate, 7));
    else setCurrentDate(subDays(currentDate, 1));
  };

  const filteredPosts = useMemo(() => {
    return posts.filter(post => {
      const matchesSearch = post.title.toLowerCase().includes(searchTerm.toLowerCase()) || 
                           post.caption.toLowerCase().includes(searchTerm.toLowerCase());
      const matchesStatus = statusFilter === "all" || post.status === statusFilter;
      const matchesType =
        postTypeFilter === "all" || post.postType === postTypeFilter;
      return matchesSearch && matchesStatus && matchesType;
    });
  }, [posts, searchTerm, statusFilter, postTypeFilter]);

  const listSortedPosts = useMemo(() => {
    return [...filteredPosts].sort(
      (a, b) => b.scheduledAt.getTime() - a.scheduledAt.getTime(),
    );
  }, [filteredPosts]);

  const totalEngagement = useMemo(() => {
    return posts.reduce((sum, p) => sum + p.likes + p.comments, 0);
  }, [posts]);

  const authPayload = {
    token: token || undefined,
    adminPassword: isAdminAuthenticated ? adminPassword : undefined,
  };

  const handlePatchPost = async (
    postId: Id<"editorialPosts">,
    patch: {
      isPosted?: boolean;
      views?: number;
      likes?: number;
      comments?: number;
    },
  ): Promise<boolean> => {
    if (!token && !isAdminAuthenticated) return false;
    try {
      await patchPostMutation({ ...authPayload, id: postId, ...patch });
      return true;
    } catch {
      toast.error("Erro ao salvar alterações.");
      return false;
    }
  };

  // Renderers
  const monthDays = useMemo(() => {
    const start = startOfWeek(startOfMonth(currentDate));
    const end = endOfWeek(endOfMonth(currentDate));
    return eachDayOfInterval({ start, end });
  }, [currentDate]);

  return (
    <div className="p-4 md:p-6 space-y-6 md:space-y-8 text-slate-50 animate-in fade-in duration-500 bg-[#0B0D0F] min-w-0 w-full">
      <div className="max-w-7xl mx-auto space-y-6 min-w-0 w-full">
        {/* Header */}
        <div className="flex flex-col sm:flex-row justify-between items-start sm:items-center gap-4 bg-[#141820] p-6 rounded-2xl border border-[#2A2F36]">
          <div className="space-y-1">
            <h1 className="text-2xl md:text-3xl font-black tracking-tight text-white uppercase">Calendário Editorial</h1>
            <p className="text-sm md:text-base text-[#6A7180] font-medium">Planeje e gerencie as postagens nas redes sociais.</p>
          </div>
          <div className="flex items-center gap-2 w-full sm:w-auto">
            <Button 
              onClick={() => {
                setSelectedPost(null);
                setIsModalOpen(true);
              }}
              className="bg-gradient-gold hover:brightness-110 font-black uppercase text-xs h-11 px-6 shadow-lg shadow-primary/20"
            >
              <Plus className="w-4 h-4 mr-2" />
              Agendar Post
            </Button>
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <Button
                  variant="outline"
                  className="bg-[#0B0D0F] border-[#2A2F36] hover:bg-[#141820] text-[#D0D5E0] font-black uppercase text-xs h-11 px-6"
                >
                  <Download className="w-4 h-4 mr-2" />
                  Exportar
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent
                align="end"
                className="bg-[#141820] border-[#2A2F36] min-w-[240px]"
              >
                <DropdownMenuItem
                  onClick={() => void handleExportForMentorIA()}
                  className="text-xs font-bold uppercase text-white cursor-pointer"
                >
                  <Sparkles className="h-4 w-4 mr-2 text-primary" />
                  Copiar para Mentor IA
                </DropdownMenuItem>
                <DropdownMenuItem
                  onClick={handleExportJson}
                  className="text-xs font-bold uppercase text-[#B8BDC7] cursor-pointer"
                >
                  <FileJson className="h-4 w-4 mr-2" />
                  Baixar JSON
                </DropdownMenuItem>
                <DropdownMenuItem
                  onClick={handleExportPDF}
                  className="text-xs font-bold uppercase text-[#B8BDC7] cursor-pointer"
                >
                  <Download className="h-4 w-4 mr-2" />
                  Imprimir / PDF
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          </div>
        </div>

        <EditorialInstagramProfileCard
          token={token || undefined}
          adminPassword={isAdminAuthenticated ? adminPassword : undefined}
          onProfileChange={setInstagramProfileForm}
        />

        {/* Migration Alert */}
        {localPostsToMigrate.length > 0 && (
          <Card className="bg-primary/10 border-primary/40 animate-in slide-in-from-top-4 duration-500 rounded-2xl overflow-hidden shadow-2xl">
            <CardContent className="p-5 flex flex-col sm:flex-row items-center justify-between gap-4">
              <div className="flex items-center gap-3">
                <div className="p-3 bg-primary rounded-xl shadow-lg shadow-primary/20">
                  <Download className="h-5 w-5 text-white" />
                </div>
                <div>
                  <h3 className="font-black text-white uppercase text-sm tracking-wider">Dados locais encontrados!</h3>
                  <p className="text-xs text-[#B8BDC7] mt-0.5">
                    Você possui {localPostsToMigrate.length} posts salvos. Deseja sincronizar com o servidor?
                  </p>
                </div>
              </div>
              <div className="flex items-center gap-2 w-full sm:w-auto">
                <Button 
                  variant="ghost" 
                  size="sm" 
                  onClick={() => {
                    localStorage.removeItem("editorial_posts");
                    setLocalPostsToMigrate([]);
                  }}
                  className="text-[#6A7180] hover:text-white font-bold text-[10px] uppercase"
                >
                  Descartar
                </Button>
                <Button 
                  size="sm" 
                  onClick={handleMigrateData}
                  disabled={isMigrating}
                  className="bg-gradient-gold hover:brightness-110 text-white font-black uppercase text-[10px] h-9 px-4 rounded-lg"
                >
                  {isMigrating ? (
                    <>
                      <Loader2 className="h-3 w-3 mr-2 animate-spin" />
                      Migrando...
                    </>
                  ) : (
                    "Migrar Agora"
                  )}
                </Button>
              </div>
            </CardContent>
          </Card>
        )}

        {/* Calendar Controls */}
        <Card className="bg-[#141820] border-[#2A2F36] rounded-2xl overflow-hidden shadow-xl">
          <CardContent className="p-4 flex flex-col md:flex-row gap-4 items-center justify-between">
            <div className="flex items-center gap-4 w-full md:w-auto justify-between">
              {view === "list" ? (
                <h2 className="text-sm md:text-lg font-black uppercase tracking-widest text-white">
                  Todos os posts
                </h2>
              ) : (
                <>
                  <div className="flex items-center gap-2">
                    <Button variant="ghost" size="icon" onClick={prevPeriod} className="h-9 w-9 rounded-xl hover:bg-[#0B0D0F] text-[#6A7180] hover:text-white border border-transparent hover:border-[#2A2F36]">
                      <ChevronLeft className="h-5 w-5" />
                    </Button>
                    <h2 className="text-sm md:text-lg font-black min-w-[120px] md:min-w-[180px] text-center uppercase tracking-widest text-white">
                      {format(currentDate, "MMMM yyyy", { locale: ptBR })}
                    </h2>
                    <Button variant="ghost" size="icon" onClick={nextPeriod} className="h-9 w-9 rounded-xl hover:bg-[#0B0D0F] text-[#6A7180] hover:text-white border border-transparent hover:border-[#2A2F36]">
                      <ChevronRight className="h-5 w-5" />
                    </Button>
                  </div>
                  <Button 
                    variant="outline" 
                    size="sm" 
                    onClick={() => setCurrentDate(new Date())}
                    className="text-[10px] font-black uppercase border-[#2A2F36] bg-[#0B0D0F] text-[#B8BDC7] hover:bg-primary hover:text-white hover:border-primary rounded-lg px-4"
                  >
                    Hoje
                  </Button>
                </>
              )}
            </div>

            <div className="flex items-center gap-2 w-full md:w-auto">
              <div className="flex bg-[#0B0D0F] border border-[#2A2F36] rounded-xl p-1 w-full md:w-auto">
                {(["month", "week", "day", "list"] as const).map((v) => (
                  <Button
                    key={v}
                    variant="ghost"
                    size="sm"
                    onClick={() => setView(v)}
                    className={cn(
                      "flex-1 md:flex-none text-[10px] font-black uppercase h-8 px-5 rounded-lg transition-all",
                      view === v ? "bg-primary text-white shadow-lg shadow-primary/20" : "text-[#5A6070] hover:text-[#B8BDC7]"
                    )}
                  >
                    {v === "month" ? "Mês" : v === "week" ? "Semana" : v === "day" ? "Dia" : "Lista"}
                  </Button>
                ))}
              </div>
            </div>
          </CardContent>
        </Card>

        {/* Search & Filter */}
        <div className="flex flex-col md:flex-row gap-4">
          <div className="relative flex-1 group">
            <Search className="absolute left-4 top-1/2 -translate-y-1/2 h-4 w-4 text-[#5A6070] group-focus-within:text-primary transition-colors" />
            <Input 
              placeholder="Buscar posts..." 
              className="pl-12 h-12 bg-[#141820] border-[#2A2F36] rounded-xl focus:border-primary/50 text-sm font-bold text-white placeholder:text-[#5A6070]"
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
            />
          </div>
          <Select value={statusFilter} onValueChange={setStatusFilter}>
            <SelectTrigger className="w-full md:w-[200px] h-12 bg-[#141820] border-[#2A2F36] rounded-xl text-sm font-black uppercase text-[#B8BDC7]">
              <SelectValue placeholder="Status" />
            </SelectTrigger>
            <SelectContent className="bg-[#141820] border-[#2A2F36]">
              <SelectItem value="all" className="text-xs font-bold uppercase text-[#B8BDC7]">Todos os Status</SelectItem>
              {Object.entries(statusLabels).map(([val, label]) => (
                <SelectItem key={val} value={val} className="text-xs font-bold uppercase text-white">{label}</SelectItem>
              ))}
            </SelectContent>
          </Select>
          <Select value={postTypeFilter} onValueChange={setPostTypeFilter}>
            <SelectTrigger className="w-full md:w-[200px] h-12 bg-[#141820] border-[#2A2F36] rounded-xl text-sm font-black uppercase text-[#B8BDC7]">
              <SelectValue placeholder="Tipo" />
            </SelectTrigger>
            <SelectContent className="bg-[#141820] border-[#2A2F36]">
              <SelectItem value="all" className="text-xs font-bold uppercase text-[#B8BDC7]">Todos os Tipos</SelectItem>
              {POST_TYPES.map((val) => (
                <SelectItem key={val} value={val} className="text-xs font-bold uppercase text-white">
                  {POST_TYPE_LABELS[val]}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>

        {/* Calendar Grid */}
        <Card className="bg-[#141820] border-[#2A2F36] rounded-2xl overflow-hidden shadow-2xl min-w-0 w-full">
          <CardContent className="p-0 min-w-0">
            {view === "month" && (
              <div className="overflow-x-auto">
                <div className="min-w-[800px]">
                  {/* Days of week */}
                  <div className="grid grid-cols-7 border-b border-[#2A2F36] bg-[#0B0D0F]/50">
                    {["Domingo", "Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado"].map((day) => (
                      <div key={day} className="py-3 text-center text-[10px] font-black text-[#5A6070] uppercase tracking-widest border-r border-[#2A2F36]/50 last:border-0">
                        {day}
                      </div>
                    ))}
                  </div>
                  {/* Grid cells */}
                  <div className="grid grid-cols-7 auto-rows-[120px] md:auto-rows-[140px]">
                    {monthDays.map((day, i) => {
                      const dayPosts = filteredPosts.filter(p => isSameDay(p.scheduledAt, day));
                      const isCurrentMonth = isSameMonth(day, currentDate);
                      const isTodayDate = isToday(day);
                      
                      return (
                        <div 
                          key={i} 
                          onDragOver={onDragOver}
                          onDrop={(e) => onDrop(e, day)}
                          className={cn(
                            "border-r border-b border-[#2A2F36] p-2 transition-all relative group",
                            !isCurrentMonth && "bg-[#0B0D0F]/20 opacity-40",
                            isTodayDate && "bg-primary/5 ring-1 ring-primary/20 inset-0 z-10"
                          )}
                        >
                          <div className="flex justify-between items-center mb-1.5">
                            <span className={cn(
                              "text-xs font-black px-1.5 py-0.5 rounded-md",
                              !isCurrentMonth ? "text-[#3A4050]" : "text-[#6A7180]",
                              isTodayDate && "bg-primary text-white shadow-lg shadow-primary/20"
                            )}>
                              {format(day, "d")}
                            </span>
                            {dayPosts.length > 0 && (
                              <span className="text-[9px] font-black text-[#5A6070] uppercase">
                                {dayPosts.length} post{dayPosts.length > 1 ? 's' : ''}
                              </span>
                            )}
                          </div>
                          
                          <div className="space-y-1.5 max-h-[85px] md:max-h-[100px] overflow-y-auto scrollbar-hide pr-0.5">
                            {dayPosts.map(post => (
                              <button
                                key={post.id}
                                draggable
                                onDragStart={(e) => onDragStart(e, post.id)}
                                onClick={() => {
                                  setSelectedPost(post);
                                  setIsModalOpen(true);
                                }}
                                className={cn(
                                  "w-full text-left p-1.5 rounded-lg text-[9px] font-black uppercase tracking-tight truncate flex items-center justify-between gap-1.5 border border-white/5",
                                  statusColors[post.status],
                                  "text-white shadow-md hover:scale-[1.02] transition-all"
                                )}
                              >
                                <div className="flex items-center gap-1.5 truncate">
                                  {(() => {
                                    const TypeIcon = POST_TYPE_ICONS[post.postType];
                                    return <TypeIcon className="h-2.5 w-2.5 shrink-0" />;
                                  })()}
                                  <span className="truncate">{post.title}</span>
                                </div>
                                <div className="shrink-0 opacity-90 scale-75">
                                  {statusIcons[post.status]}
                                </div>
                              </button>
                            ))}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                  {posts.length === 0 && !isLoading && (
                    <div className="p-20 text-center border-t border-[#2A2F36] bg-[#0B0D0F]/30">
                      <div className="w-16 h-16 bg-[#141820] rounded-2xl flex items-center justify-center mx-auto mb-4 border border-[#2A2F36] shadow-xl">
                        <CalendarIcon className="h-8 w-8 text-[#2A2F36]" />
                      </div>
                      <p className="text-[#B8BDC7] font-black uppercase text-sm tracking-widest">Nenhum post agendado</p>
                      <p className="text-xs text-[#5A6070] mt-2 font-medium">Clique em "Agendar Post" para começar o seu planejamento.</p>
                    </div>
                  )}
                </div>
              </div>
            )}
            
            {view === "list" && (
              <div className="w-full min-w-0 max-h-[70vh] overflow-auto p-4 md:p-6">
                {listSortedPosts.length > 0 ? (
                  <Table className="min-w-[920px]">
                    <TableHeader className="bg-[#0B0D0F]/50">
                      <TableRow className="border-[#2A2F36] hover:bg-transparent">
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap w-[100px]">Data</TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] min-w-[160px]">Post</TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap">Tipo</TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap">Status</TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap">Postado</TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap w-[88px]">
                          <Eye className="h-3 w-3 inline mr-1" /> Views
                        </TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap w-[88px]">
                          <Heart className="h-3 w-3 inline mr-1" /> Curtidas
                        </TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] whitespace-nowrap w-[88px]">
                          <MessageCircle className="h-3 w-3 inline mr-1" /> Coment.
                        </TableHead>
                        <TableHead className="text-[10px] font-black uppercase text-[#5A6070] w-12 shrink-0" />
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {listSortedPosts.map((post) => (
                        <EditorialPostListRow
                          key={post.id}
                          post={post}
                          onEdit={() => {
                            setSelectedPost(post);
                            setIsModalOpen(true);
                          }}
                          onDuplicate={() => handleDuplicatePost(post)}
                          onDelete={() => handleDeletePost(post.id)}
                          onPatch={handlePatchPost}
                        />
                      ))}
                    </TableBody>
                  </Table>
                ) : (
                  <div className="py-20 text-center bg-[#0B0D0F]/30 rounded-2xl border border-dashed border-[#2A2F36]">
                    <div className="w-16 h-16 bg-[#141820] rounded-2xl flex items-center justify-center mx-auto mb-4 border border-[#2A2F36] shadow-xl">
                      <Search className="h-8 w-8 text-[#2A2F36]" />
                    </div>
                    <p className="text-[#B8BDC7] font-black uppercase text-sm tracking-widest">Nenhum post encontrado</p>
                    <p className="text-xs text-[#5A6070] mt-2 font-medium">Tente ajustar seus filtros de busca.</p>
                  </div>
                )}
              </div>
            )}
            
            {(view === "week" || view === "day") && (
              <div className="p-20 text-center text-[#5A6070] italic font-medium bg-[#0B0D0F]/30">
                <Loader2 className="w-8 h-8 text-primary animate-spin mx-auto mb-4" />
                A visualização de {view === "week" ? "semana" : "dia"} está sendo otimizada.<br />
                <span className="text-[10px] font-black uppercase mt-2 block">Use a visualização mensal por enquanto.</span>
              </div>
            )}
          </CardContent>
        </Card>
      </div>

      {/* Quick Stats */}
      <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-4 gap-4 max-w-7xl mx-auto print:hidden">
        {[
          { label: "Postados no Instagram", value: posts.filter(p => p.isPosted).length, icon: CheckCircle2, color: "text-emerald-500", bg: "bg-emerald-500/10" },
          { label: "Agendados", value: posts.filter(p => p.status === "scheduled").length, icon: Clock, color: "text-primary", bg: "bg-primary/10" },
          { label: "Engajamento total", value: totalEngagement, icon: Heart, color: "text-pink-500", bg: "bg-pink-500/10" },
          { label: "Visualizações", value: posts.reduce((s, p) => s + p.views, 0), icon: Eye, color: "text-blue-400", bg: "bg-blue-400/10" },
        ].map((stat, i) => (
          <Card key={i} className="bg-[#141820] border-[#2A2F36] rounded-2xl overflow-hidden shadow-lg hover:border-primary/30 transition-all group">
            <CardContent className="p-6">
              <div className="flex items-center justify-between">
                <div className="space-y-1">
                  <p className="text-[10px] font-black text-[#5A6070] uppercase tracking-widest">{stat.label}</p>
                  <p className="text-3xl font-black text-white">{stat.value}</p>
                </div>
                <div className={cn("p-3 rounded-xl transition-all group-hover:scale-110", stat.bg)}>
                  <stat.icon className={cn("h-6 w-6", stat.color)} />
                </div>
              </div>
            </CardContent>
          </Card>
        ))}
      </div>

      {/* Post Detail / Create Modal */}
      <PostModal 
        isOpen={isModalOpen} 
        onClose={() => {
          setIsModalOpen(false);
          setSelectedPost(null);
        }}
        post={selectedPost}
        onSave={handleSavePost}
        onDelete={handleDeletePost}
        onDuplicate={handleDuplicatePost}
        token={token || undefined}
        adminPassword={isAdminAuthenticated ? adminPassword : undefined}
      />
    </div>
  );
}

function PostTypeBadge({ postType }: { postType: EditorialPostType }) {
  const Icon = POST_TYPE_ICONS[postType];
  return (
    <Badge
      variant="outline"
      className="text-[8px] font-black uppercase border-[#2A2F36] text-[#B8BDC7] gap-1"
    >
      <Icon className="h-3 w-3" />
      {POST_TYPE_LABELS[postType]}
    </Badge>
  );
}

function EditorialPostListRow({
  post,
  onEdit,
  onDuplicate,
  onDelete,
  onPatch,
}: {
  post: Post;
  onEdit: () => void;
  onDuplicate: () => void;
  onDelete: () => void;
  onPatch: (
    postId: Id<"editorialPosts">,
    patch: { isPosted?: boolean; views?: number; likes?: number; comments?: number },
  ) => Promise<boolean>;
}) {
  const [saving, setSaving] = useState(false);
  const [views, setViews] = useState(String(post.views));
  const [likes, setLikes] = useState(String(post.likes));
  const [comments, setComments] = useState(String(post.comments));

  React.useEffect(() => {
    setViews(String(post.views));
    setLikes(String(post.likes));
    setComments(String(post.comments));
  }, [post.views, post.likes, post.comments]);

  const postId = post._id;
  if (!postId) return null;

  const saveMetric = async (field: "views" | "likes" | "comments", raw: string) => {
    const num = Math.max(0, parseInt(raw, 10) || 0);
    if (num === post[field]) return;
    setSaving(true);
    const ok = await onPatch(postId, { [field]: num });
    if (!ok) {
      if (field === "views") setViews(String(post.views));
      if (field === "likes") setLikes(String(post.likes));
      if (field === "comments") setComments(String(post.comments));
    }
    setSaving(false);
  };

  const handlePostedToggle = async (checked: boolean) => {
    setSaving(true);
    await onPatch(postId, { isPosted: checked });
    setSaving(false);
  };

  return (
    <TableRow
      className="border-[#2A2F36] hover:bg-[#0B0D0F]/50 cursor-pointer"
      onClick={onEdit}
    >
      <TableCell className="text-[10px] font-bold text-[#B8BDC7] whitespace-nowrap">
        <div>{format(post.scheduledAt, "dd/MM/yyyy", { locale: ptBR })}</div>
        <div className="text-[#5A6070]">{format(post.scheduledAt, "HH:mm")}</div>
      </TableCell>
      <TableCell>
        <div className="flex items-center gap-2 min-w-0">
          <div className={cn("p-1.5 rounded-lg shrink-0", statusColors[post.status])}>
            {(() => {
              const TypeIcon = POST_TYPE_ICONS[post.postType];
              return <TypeIcon className="h-3.5 w-3.5 text-white" />;
            })()}
          </div>
          <span className="text-xs font-black text-white uppercase truncate">{post.title}</span>
        </div>
      </TableCell>
      <TableCell onClick={(e) => e.stopPropagation()}>
        <PostTypeBadge postType={post.postType} />
      </TableCell>
      <TableCell>
        <Badge className={cn("text-[8px] font-black uppercase", statusColors[post.status])}>
          {statusLabels[post.status]}
        </Badge>
      </TableCell>
      <TableCell onClick={(e) => e.stopPropagation()}>
        <div className="flex items-center gap-2">
          <Switch
            checked={post.isPosted}
            onCheckedChange={handlePostedToggle}
            disabled={saving}
          />
          {saving && <Loader2 className="h-3 w-3 animate-spin text-[#5A6070]" />}
        </div>
      </TableCell>
      <TableCell onClick={(e) => e.stopPropagation()} className="whitespace-nowrap">
        <Input
          type="number"
          min={0}
          value={views}
          onChange={(e) => setViews(e.target.value)}
          onBlur={() => saveMetric("views", views)}
          className="h-8 w-[72px] bg-[#0B0D0F] border-[#2A2F36] text-xs font-bold"
        />
      </TableCell>
      <TableCell onClick={(e) => e.stopPropagation()} className="whitespace-nowrap">
        <Input
          type="number"
          min={0}
          value={likes}
          onChange={(e) => setLikes(e.target.value)}
          onBlur={() => saveMetric("likes", likes)}
          className="h-8 w-[72px] bg-[#0B0D0F] border-[#2A2F36] text-xs font-bold"
        />
      </TableCell>
      <TableCell onClick={(e) => e.stopPropagation()} className="whitespace-nowrap">
        <Input
          type="number"
          min={0}
          value={comments}
          onChange={(e) => setComments(e.target.value)}
          onBlur={() => saveMetric("comments", comments)}
          className="h-8 w-[72px] bg-[#0B0D0F] border-[#2A2F36] text-xs font-bold"
        />
      </TableCell>
      <TableCell onClick={(e) => e.stopPropagation()} className="w-12 shrink-0">
        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <Button variant="ghost" size="icon" className="h-8 w-8 text-[#5A6070] hover:text-white">
              <MoreVertical className="h-4 w-4" />
            </Button>
          </DropdownMenuTrigger>
          <DropdownMenuContent className="bg-[#141820] border-[#2A2F36]">
            <DropdownMenuItem onClick={onEdit} className="text-xs font-bold uppercase">
              <Edit className="h-3.5 w-3.5 mr-2" /> Editar
            </DropdownMenuItem>
            <DropdownMenuItem onClick={onDuplicate} className="text-xs font-bold uppercase">
              <Copy className="h-3.5 w-3.5 mr-2" /> Duplicar
            </DropdownMenuItem>
            <DropdownMenuItem onClick={onDelete} className="text-xs font-bold uppercase text-rose-500">
              <Trash2 className="h-3.5 w-3.5 mr-2" /> Excluir
            </DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
      </TableCell>
    </TableRow>
  );
}

// Sub-components
function PostModal({ 
  isOpen, 
  onClose, 
  post, 
  onSave, 
  onDelete, 
  onDuplicate,
  token,
  adminPassword
}: { 
  isOpen: boolean, 
  onClose: () => void, 
  post?: Post | null,
  onSave: (
    values: PostFormValues,
    pendingMediaFiles: Map<string, File>,
    postId?: Id<"editorialPosts">,
    options?: { silent?: boolean },
  ) => Promise<{ id: Id<"editorialPosts">; mediaUrls: string[] } | null>,
  onDelete: (id: string) => void,
  onDuplicate: (post: Post) => void,
  token?: string,
  adminPassword?: string
}) {
  const [activeTab, setActiveTab] = useState("content");
  const [saveStatus, setSaveStatus] = useState<"idle" | "saving" | "saved" | "error">("idle");
  const [savedPostId, setSavedPostId] = useState<string | undefined>(post?.id);
  const [showAdvancedMetrics, setShowAdvancedMetrics] = useState(false);
  const pendingMediaFilesRef = useRef<Map<string, File>>(new Map());
  const localPostIdRef = useRef<Id<"editorialPosts"> | undefined>(undefined);
  const skipAutoSaveRef = useRef(true);
  const saveTimerRef = useRef<ReturnType<typeof setTimeout>>();
  const saveInFlightRef = useRef(false);
  const pendingSaveRef = useRef(false);
  const savedStatusTimerRef = useRef<ReturnType<typeof setTimeout>>();

  const clearPendingMediaFiles = () => {
    for (const url of pendingMediaFilesRef.current.keys()) {
      URL.revokeObjectURL(url);
    }
    pendingMediaFilesRef.current.clear();
  };

  const registerMediaFiles = (files: File[]) => {
    return files.map((file) => {
      const url = URL.createObjectURL(file);
      pendingMediaFilesRef.current.set(url, file);
      return url;
    });
  };

  const removeMediaUrl = (url: string, urls: string[]) => {
    if (url.startsWith("blob:")) {
      pendingMediaFilesRef.current.delete(url);
      URL.revokeObjectURL(url);
    }
    return urls.filter((item) => item !== url);
  };

  const form = useForm<PostFormValues>({
    resolver: zodResolver(postSchema),
    shouldUnregister: false,
    defaultValues: {
      title: "",
      caption: "",
      hashtags: "",
      scheduledDate: format(new Date(), "yyyy-MM-dd"),
      scheduledTime: format(new Date(), "HH:mm"),
      status: "draft",
      campaign: "",
      postType: "feed_photo",
      script: "",
      mediaType: "image",
      mediaUrls: [],
      isPosted: false,
      views: 0,
      likes: 0,
      comments: 0,
      instagramMediaId: "",
    }
  });

  React.useEffect(() => {
    skipAutoSaveRef.current = true;
    clearPendingMediaFiles();
    localPostIdRef.current = post?._id;
    setSavedPostId(post?.id);
    if (post) {
      form.reset({
        title: post.title,
        caption: post.caption,
        hashtags: post.hashtags,
        scheduledDate: format(post.scheduledAt, "yyyy-MM-dd"),
        scheduledTime: format(post.scheduledAt, "HH:mm"),
        status: post.status,
        campaign: post.campaign || "",
        postType: post.postType,
        script: post.script || "",
        mediaType: post.mediaType,
        mediaUrls: post.mediaUrls || [],
        isPosted: post.isPosted,
        views: post.views,
        likes: post.likes,
        comments: post.comments,
        instagramMediaId: post.instagramMediaId || "",
      });
    } else {
      form.reset({
        title: "",
        caption: "",
        hashtags: "",
        scheduledDate: format(new Date(), "yyyy-MM-dd"),
        scheduledTime: format(new Date(), "HH:mm"),
        status: "draft",
        campaign: "",
        postType: "feed_photo",
        script: "",
        mediaType: "image",
        mediaUrls: [],
        isPosted: false,
        views: 0,
        likes: 0,
        comments: 0,
        instagramMediaId: "",
      });
    }
  }, [post, form]);

  const syncUploadedMediaUrls = React.useCallback((previousUrls: string[], nextUrls: string[]) => {
    previousUrls.forEach((url, index) => {
      if (url.startsWith("blob:") && nextUrls[index] && nextUrls[index] !== url) {
        pendingMediaFilesRef.current.delete(url);
        URL.revokeObjectURL(url);
      }
    });
    skipAutoSaveRef.current = true;
    form.setValue("mediaUrls", nextUrls, { shouldDirty: true });
  }, [form]);

  const watchCaption = form.watch("caption");
  const watchPostType = form.watch("postType");
  const watchScript = form.watch("script");
  const watchMediaType = form.watch("mediaType");
  const watchViews = form.watch("views");
  const watchLikes = form.watch("likes");
  const watchComments = form.watch("comments");
  const watchedFormValues = form.watch();

  const runAutoSave = React.useCallback(async (force = false) => {
    if (!force && !isOpen) return;
    if (saveInFlightRef.current) {
      pendingSaveRef.current = true;
      return;
    }

    const values = form.getValues();
    const parsed = postSchema.safeParse(values);
    if (!parsed.success) return;

    saveInFlightRef.current = true;
    setSaveStatus("saving");

    const payload =
      !post && !localPostIdRef.current && values.status === "draft"
        ? { ...values, status: "scheduled" as const }
        : values;

    try {
      const previousMediaUrls = values.mediaUrls;
      const result = await onSave(
        payload,
        pendingMediaFilesRef.current,
        localPostIdRef.current ?? post?._id,
        { silent: true },
      );

      if (result) {
        localPostIdRef.current = result.id;
        setSavedPostId(result.id);
        if (result.mediaUrls.some((url, index) => url !== previousMediaUrls[index])) {
          syncUploadedMediaUrls(previousMediaUrls, result.mediaUrls);
        }
        setSaveStatus("saved");
        if (savedStatusTimerRef.current) clearTimeout(savedStatusTimerRef.current);
        savedStatusTimerRef.current = setTimeout(() => setSaveStatus("idle"), 2000);
      }
    } catch {
      setSaveStatus("error");
    } finally {
      saveInFlightRef.current = false;
      if (pendingSaveRef.current) {
        pendingSaveRef.current = false;
        if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
        saveTimerRef.current = setTimeout(() => {
          void runAutoSave();
        }, 400);
      }
    }
  }, [form, isOpen, onSave, post, syncUploadedMediaUrls]);

  React.useEffect(() => {
    if (!isOpen) return;
    if (skipAutoSaveRef.current) {
      skipAutoSaveRef.current = false;
      return;
    }

    if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    saveTimerRef.current = setTimeout(() => {
      void runAutoSave();
    }, 800);

    return () => {
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    };
  }, [watchedFormValues, isOpen, runAutoSave]);

  React.useEffect(() => {
    if (isOpen) return;

    void (async () => {
      if (saveTimerRef.current) {
        clearTimeout(saveTimerRef.current);
        saveTimerRef.current = undefined;
      }
      await runAutoSave(true);
      clearPendingMediaFiles();
      localPostIdRef.current = undefined;
      setSavedPostId(undefined);
      setSaveStatus("idle");
      if (savedStatusTimerRef.current) clearTimeout(savedStatusTimerRef.current);
    })();
  }, [isOpen, runAutoSave]);

  const handleOpenChange = (open: boolean) => {
    if (!open) onClose();
  };

  return (
    <Dialog open={isOpen} onOpenChange={handleOpenChange}>
      <DialogContent fullscreenMobile className="max-w-4xl bg-[#141820] border-[#2A2F36] text-white rounded-3xl shadow-2xl">
        <DialogHeader className="pb-4 border-b border-[#2A2F36]">
          <div className="flex items-center justify-between gap-4">
            <DialogTitle className="flex items-center gap-3 text-xl font-black uppercase tracking-tight">
              <div className="p-2 rounded-xl bg-pink-500/10 border border-pink-500/20">
                <Instagram className="h-5 w-5 text-pink-500" />
              </div>
              {post || savedPostId ? "Editar Post" : "Novo Post para Instagram"}
            </DialogTitle>
            <div className="text-[10px] font-black uppercase tracking-widest shrink-0">
              {saveStatus === "saving" && (
                <span className="flex items-center gap-1.5 text-[#5A6070]">
                  <Loader2 className="h-3.5 w-3.5 animate-spin" />
                  Salvando...
                </span>
              )}
              {saveStatus === "saved" && (
                <span className="flex items-center gap-1.5 text-emerald-500">
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  Salvo
                </span>
              )}
              {saveStatus === "error" && (
                <span className="flex items-center gap-1.5 text-rose-500">
                  <AlertCircle className="h-3.5 w-3.5" />
                  Erro ao salvar
                </span>
              )}
            </div>
          </div>
        </DialogHeader>
        
        <Form {...form}>
          <div className="space-y-6 pt-4">
            <Tabs value={activeTab} onValueChange={setActiveTab} className="w-full">
              <TabsList className="bg-[#0B0D0F] border border-[#2A2F36] p-1 h-12 rounded-xl">
                <TabsTrigger 
                  value="content" 
                  className="rounded-lg data-[state=active]:bg-[#141820] data-[state=active]:text-white font-black uppercase text-[10px] tracking-widest px-6"
                >
                  Conteúdo
                </TabsTrigger>
                <TabsTrigger 
                  value="script" 
                  className="rounded-lg data-[state=active]:bg-[#141820] data-[state=active]:text-white font-black uppercase text-[10px] tracking-widest px-6"
                >
                  Roteiro
                </TabsTrigger>
                <TabsTrigger 
                  value="schedule" 
                  className="rounded-lg data-[state=active]:bg-[#141820] data-[state=active]:text-white font-black uppercase text-[10px] tracking-widest px-6"
                >
                  Agendamento
                </TabsTrigger>
                <TabsTrigger 
                  value="performance" 
                  className="rounded-lg data-[state=active]:bg-[#141820] data-[state=active]:text-white font-black uppercase text-[10px] tracking-widest px-6"
                >
                  Desempenho
                </TabsTrigger>
                <TabsTrigger 
                  value="preview" 
                  className="rounded-lg data-[state=active]:bg-[#141820] data-[state=active]:text-white font-black uppercase text-[10px] tracking-widest px-6"
                >
                  Preview do Feed
                </TabsTrigger>
              </TabsList>
              
              <div className="mt-8 grid grid-cols-1 lg:grid-cols-2 gap-8">
                {/* Form Side */}
                <div className="space-y-6">
                  <TabsContent value="content" forceMount className="mt-0 space-y-6 data-[state=inactive]:hidden">
                    <FormField
                      control={form.control}
                      name="postType"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                            Tipo de post
                          </FormLabel>
                          <Select
                            onValueChange={(val) => {
                              const postType = val as EditorialPostType;
                              field.onChange(postType);
                              form.setValue(
                                "mediaType",
                                defaultMediaTypeForPostType(postType),
                              );
                              if (postType === "reel") {
                                setActiveTab("script");
                              }
                            }}
                            value={field.value}
                          >
                            <FormControl>
                              <SelectTrigger className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold">
                                <SelectValue placeholder="Tipo de post" />
                              </SelectTrigger>
                            </FormControl>
                            <SelectContent className="bg-[#141820] border-[#2A2F36] text-white">
                              {POST_TYPES.map((type) => (
                                <SelectItem
                                  key={type}
                                  value={type}
                                  className="text-xs font-bold"
                                >
                                  {POST_TYPE_LABELS[type]}
                                </SelectItem>
                              ))}
                            </SelectContent>
                          </Select>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="title"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7] flex items-center gap-2">
                            Título Interno
                            {statusIcons[form.watch("status")]}
                          </FormLabel>
                          <FormControl>
                            <Input placeholder="Ex: Dica de Treino BJJ" className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold" {...field} />
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="caption"
                      render={({ field }) => (
                        <FormItem>
                          <div className="flex items-center justify-between">
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Legenda</FormLabel>
                            <Button
                              type="button"
                              variant="ghost"
                              size="sm"
                              className="h-6 px-2 text-[9px] font-black uppercase tracking-widest text-primary hover:text-primary hover:bg-primary/10 gap-1.5 transition-all"
                              onClick={() => {
                                navigator.clipboard.writeText(field.value);
                                toast.success("Legenda copiada!");
                              }}
                            >
                              <Copy className="w-3 h-3" /> Copiar
                            </Button>
                          </div>
                          <FormControl>
                            <Textarea 
                              placeholder="Escreva sua legenda aqui..." 
                              className="bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 min-h-[140px] text-sm font-bold resize-none rounded-2xl p-4" 
                              {...field}
                            />
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="hashtags"
                      render={({ field }) => (
                        <FormItem>
                          <div className="flex items-center justify-between">
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Hashtags</FormLabel>
                            <Button
                              type="button"
                              variant="ghost"
                              size="sm"
                              className="h-6 px-2 text-[9px] font-black uppercase tracking-widest text-primary hover:text-primary hover:bg-primary/10 gap-1.5 transition-all"
                              onClick={() => {
                                navigator.clipboard.writeText(field.value);
                                toast.success("Hashtags copiadas!");
                              }}
                            >
                              <Copy className="w-3 h-3" /> Copiar
                            </Button>
                          </div>
                          <FormControl>
                            <Input placeholder="#bjj #fightflow #treino" className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold" {...field} />
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="mediaType"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Tipo de Mídia</FormLabel>
                          <Select onValueChange={(val) => {
                            field.onChange(val);
                            clearPendingMediaFiles();
                            form.setValue("mediaUrls", []); // Limpa mídias ao trocar tipo
                          }} defaultValue={field.value}>
                            <FormControl>
                              <SelectTrigger className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold">
                                <SelectValue placeholder="Selecione o tipo" />
                              </SelectTrigger>
                            </FormControl>
                            <SelectContent className="bg-[#141820] border-[#2A2F36] text-white">
                              <SelectItem value="image" className="text-xs font-bold">Foto</SelectItem>
                              <SelectItem value="video" className="text-xs font-bold">Vídeo / Reel</SelectItem>
                            </SelectContent>
                          </Select>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="mediaUrls"
                      render={({ field }) => (
                        <FormItem className="space-y-4">
                          <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Mídia (Arraste para reordenar)</FormLabel>
                          <FormControl>
                            <div className="space-y-4">
                              {field.value.length > 0 && (
                                <div className="grid grid-cols-3 gap-3">
                                  {field.value.map((url, index) => (
                                    <div key={index} className="relative aspect-square rounded-2xl overflow-hidden group border border-[#2A2F36] bg-[#0B0D0F]">
                                      {watchMediaType === "image" ? (
                                        <PostMedia 
                                          url={url} 
                                          alt={`Mídia ${index + 1}`} 
                                          token={token}
                                          adminPassword={adminPassword}
                                        />
                                      ) : (
                                        <div className="w-full h-full flex items-center justify-center bg-[#0B0D0F]">
                                          <Video className="h-8 w-8 text-[#5A6070]" />
                                        </div>
                                      )}
                                      <button
                                        type="button"
                                        onClick={() => {
                                          field.onChange(removeMediaUrl(url, field.value));
                                        }}
                                        className="absolute top-2 right-2 bg-rose-500 text-white p-1.5 rounded-xl opacity-0 group-hover:opacity-100 transition-opacity shadow-lg"
                                      >
                                        <Trash2 className="h-3.5 w-3.5" />
                                      </button>
                                      <div className="absolute bottom-2 left-2 bg-black/60 backdrop-blur-sm px-2 py-0.5 rounded-lg text-[10px] font-black">
                                        {index + 1}
                                      </div>
                                    </div>
                                  ))}
                                  {field.value.length < 10 && (
                                    <label className="aspect-square border-2 border-dashed border-[#2A2F36] rounded-2xl flex flex-col items-center justify-center hover:border-primary/50 transition-all cursor-pointer bg-[#0B0D0F]/50 group">
                                      <div className="p-3 rounded-xl bg-[#141820] border border-[#2A2F36] group-hover:text-primary transition-colors">
                                        <Plus className="h-6 w-6 text-[#5A6070]" />
                                      </div>
                                      <span className="text-[10px] font-black uppercase tracking-widest text-[#5A6070] mt-2">Adicionar</span>
                                      <input 
                                        type="file" 
                                        className="hidden" 
                                        multiple 
                                        accept={watchMediaType === "image" ? "image/*" : "video/*"}
                                        onChange={(e) => {
                                          const files = Array.from(e.target.files || []);
                                          const newUrls = registerMediaFiles(files);
                                          field.onChange([...field.value, ...newUrls]);
                                          e.target.value = "";
                                        }}
                                      />
                                    </label>
                                  )}
                                </div>
                              )}

                              {field.value.length === 0 && (
                                <div className="border-2 border-dashed border-[#2A2F36] rounded-3xl p-10 text-center hover:border-primary/50 transition-all cursor-pointer bg-[#0B0D0F] relative group">
                                  <input 
                                    type="file" 
                                    className="absolute inset-0 opacity-0 cursor-pointer" 
                                    multiple
                                    accept={watchMediaType === "image" ? "image/*" : "video/*"} 
                                    onChange={(e) => {
                                      clearPendingMediaFiles();
                                      const files = Array.from(e.target.files || []);
                                      const newUrls = registerMediaFiles(files);
                                      field.onChange(newUrls);
                                      e.target.value = "";
                                    }}
                                  />
                                  <div className="flex flex-col items-center">
                                    <div className="p-5 rounded-3xl bg-[#141820] border border-[#2A2F36] mb-4 group-hover:text-primary transition-colors">
                                      {watchMediaType === "image" ? <ImageIcon className="h-10 w-10 text-[#5A6070]" /> : <Video className="h-10 w-10 text-[#5A6070]" />}
                                    </div>
                                    <p className="text-sm font-black uppercase tracking-widest text-white">Arraste {watchMediaType === "image" ? "fotos" : "vídeos"} aqui</p>
                                    <p className="text-[10px] text-[#5A6070] mt-2 font-medium">Ou clique para selecionar múltiplos arquivos</p>
                                  </div>
                                </div>
                              )}
                            </div>
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                  </TabsContent>

                  <TabsContent value="script" forceMount className="mt-0 space-y-4 data-[state=inactive]:hidden">
                    {watchPostType === "reel" && (
                      <p className="text-[10px] text-primary/90 font-bold uppercase tracking-widest">
                        Roteiro obrigatório para Reels
                      </p>
                    )}
                    <FormField
                      control={form.control}
                      name="script"
                      render={({ field }) => (
                        <FormItem>
                          <div className="flex flex-wrap items-center justify-between gap-2">
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7] flex items-center gap-1.5">
                              <Clapperboard className="h-3.5 w-3.5" />
                              Roteiro (Markdown)
                            </FormLabel>
                            <div className="flex gap-2">
                              {watchPostType === "reel" && (
                                <Button
                                  type="button"
                                  variant="ghost"
                                  size="sm"
                                  className="h-7 px-2 text-[9px] font-black uppercase text-primary hover:bg-primary/10"
                                  onClick={() => {
                                    const theme = form.getValues("title");
                                    field.onChange(
                                      buildReelScriptTemplate({ theme, durationSeconds: 30 }),
                                    );
                                    toast.success("Template Reels inserido.");
                                  }}
                                >
                                  Inserir template
                                </Button>
                              )}
                              <Button
                                type="button"
                                variant="ghost"
                                size="sm"
                                className="h-7 px-2 text-[9px] font-black uppercase text-[#B8BDC7] hover:text-white"
                                onClick={() => {
                                  navigator.clipboard.writeText(field.value || "");
                                  toast.success("Roteiro copiado!");
                                }}
                              >
                                <Copy className="w-3 h-3 mr-1" /> Copiar
                              </Button>
                            </div>
                          </div>
                          <FormControl>
                            <Textarea
                              placeholder="Cole ou escreva o roteiro com cenas, narração, CTA..."
                              className="min-h-[420px] bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-xs font-mono leading-relaxed resize-y rounded-2xl p-4"
                              {...field}
                            />
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                  </TabsContent>

                  <TabsContent value="schedule" forceMount className="mt-0 space-y-6 data-[state=inactive]:hidden">
                    <div className="grid grid-cols-2 gap-4">
                      <FormField
                        control={form.control}
                        name="scheduledDate"
                        render={({ field }) => (
                          <FormItem>
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Data de Publicação</FormLabel>
                            <FormControl>
                              <Input type="date" className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold" {...field} />
                            </FormControl>
                            <FormMessage />
                          </FormItem>
                        )}
                      />
                      <FormField
                        control={form.control}
                        name="scheduledTime"
                        render={({ field }) => (
                          <FormItem>
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Horário</FormLabel>
                            <FormControl>
                              <Input type="time" className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold" {...field} />
                            </FormControl>
                            <FormMessage />
                          </FormItem>
                        )}
                      />
                    </div>
                    <FormField
                      control={form.control}
                      name="status"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Status</FormLabel>
                          <Select onValueChange={field.onChange} defaultValue={field.value}>
                            <FormControl>
                              <SelectTrigger className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold">
                                <SelectValue />
                              </SelectTrigger>
                            </FormControl>
                            <SelectContent className="bg-[#141820] border-[#2A2F36] text-white">
                              <SelectItem value="draft" className="text-xs font-bold">Rascunho</SelectItem>
                              <SelectItem value="scheduled" className="text-xs font-bold">Agendado</SelectItem>
                              {(post?.status === "published" || form.watch("isPosted")) && (
                                <SelectItem value="published" className="text-xs font-bold">Publicado</SelectItem>
                              )}
                              {post?.status === "error" && <SelectItem value="error" className="text-xs font-bold">Erro</SelectItem>}
                            </SelectContent>
                          </Select>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="campaign"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">Campanha (Opcional)</FormLabel>
                          <FormControl>
                            <Input placeholder="Ex: Verão 2024" className="h-12 bg-[#0B0D0F] border-[#2A2F36] focus:border-primary/50 text-sm font-bold" {...field} />
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />
                  </TabsContent>

                  <TabsContent value="performance" forceMount className="mt-0 space-y-6 data-[state=inactive]:hidden">
                    <FormField
                      control={form.control}
                      name="isPosted"
                      render={({ field }) => (
                        <FormItem className="flex items-center justify-between rounded-2xl border border-[#2A2F36] p-4 bg-[#0B0D0F]">
                          <div className="space-y-0.5">
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                              Postado no Instagram
                            </FormLabel>
                            <p className="text-[10px] text-[#5A6070] font-medium">
                              Marque quando o conteúdo já estiver no ar.
                            </p>
                          </div>
                          <FormControl>
                            <Switch
                              checked={field.value ?? false}
                              onCheckedChange={(checked) => {
                                field.onChange(checked);
                                if (checked) {
                                  form.setValue("status", "published");
                                }
                              }}
                            />
                          </FormControl>
                        </FormItem>
                      )}
                    />
                    <div className="grid grid-cols-3 gap-4">
                      <FormField
                        control={form.control}
                        name="views"
                        render={({ field }) => (
                          <FormItem>
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7] flex items-center gap-1">
                              <Eye className="h-3 w-3" /> Visualizações
                            </FormLabel>
                            <FormControl>
                              <Input
                                type="number"
                                min={0}
                                className="h-12 bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold"
                                {...field}
                                value={field.value ?? 0}
                                onChange={(e) => field.onChange(Math.max(0, parseInt(e.target.value, 10) || 0))}
                              />
                            </FormControl>
                            <FormMessage />
                          </FormItem>
                        )}
                      />
                      <FormField
                        control={form.control}
                        name="likes"
                        render={({ field }) => (
                          <FormItem>
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7] flex items-center gap-1">
                              <Heart className="h-3 w-3" /> Curtidas
                            </FormLabel>
                            <FormControl>
                              <Input
                                type="number"
                                min={0}
                                className="h-12 bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold"
                                {...field}
                                value={field.value ?? 0}
                                onChange={(e) => field.onChange(Math.max(0, parseInt(e.target.value, 10) || 0))}
                              />
                            </FormControl>
                            <FormMessage />
                          </FormItem>
                        )}
                      />
                      <FormField
                        control={form.control}
                        name="comments"
                        render={({ field }) => (
                          <FormItem>
                            <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7] flex items-center gap-1">
                              <MessageCircle className="h-3 w-3" /> Comentários
                            </FormLabel>
                            <FormControl>
                              <Input
                                type="number"
                                min={0}
                                className="h-12 bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold"
                                {...field}
                                value={field.value ?? 0}
                                onChange={(e) => field.onChange(Math.max(0, parseInt(e.target.value, 10) || 0))}
                              />
                            </FormControl>
                            <FormMessage />
                          </FormItem>
                        )}
                      />
                    </div>
                    <div className="space-y-2">
                      <Button
                        type="button"
                        variant="ghost"
                        className="text-[10px] font-black uppercase text-[#5A6070] hover:text-white p-0 h-auto"
                        onClick={() => setShowAdvancedMetrics((v) => !v)}
                      >
                        {showAdvancedMetrics ? "Ocultar" : "Mostrar"} opções avançadas (API Instagram)
                      </Button>
                      {showAdvancedMetrics && (
                        <FormField
                          control={form.control}
                          name="instagramMediaId"
                          render={({ field }) => (
                            <FormItem>
                              <FormLabel className="text-[10px] font-black uppercase tracking-widest text-[#B8BDC7]">
                                ID da mídia Instagram
                              </FormLabel>
                              <FormControl>
                                <Input
                                  placeholder="Ex: 17900000000000000"
                                  className="h-12 bg-[#0B0D0F] border-[#2A2F36] text-sm font-bold"
                                  {...field}
                                />
                              </FormControl>
                              <p className="text-[10px] text-[#5A6070]">
                                Reservado para sincronização automática de métricas no futuro.
                              </p>
                              <FormMessage />
                            </FormItem>
                          )}
                        />
                      )}
                    </div>
                  </TabsContent>

                  <TabsContent value="preview" className="mt-0">
                    <div className="bg-black rounded-[2.5rem] p-4 pt-10 pb-10 border-[8px] border-[#2A2F36] shadow-2xl max-w-[340px] mx-auto relative overflow-hidden">
                      <div className="bg-black rounded-3xl overflow-hidden h-full">
                        {/* Instagram Preview Header */}
                        <div className="p-4 flex items-center justify-between border-b border-white/5">
                          <div className="flex items-center gap-3">
                            <div className="h-8 w-8 rounded-full bg-gradient-to-tr from-yellow-400 via-pink-500 to-purple-600 p-0.5">
                              <div className="h-full w-full rounded-full bg-black border-2 border-black"></div>
                            </div>
                            <span className="text-[11px] font-black">fightflow_ct</span>
                          </div>
                          <MoreHorizontal className="w-4 h-4 text-slate-400" />
                        </div>
                        {/* Media */}
                        <div className="aspect-square bg-slate-900 flex items-center justify-center relative">
                          {form.watch("mediaUrls") && form.watch("mediaUrls").length > 0 ? (
                            <>
                              {watchMediaType === "image" ? (
                                <PostMedia 
                                  url={form.watch("mediaUrls")[0]} 
                                  alt="Preview" 
                                  token={token}
                                  adminPassword={adminPassword}
                                />
                              ) : (
                                <div className="w-full h-full flex items-center justify-center bg-slate-900">
                                  <Video className="h-12 w-12 text-slate-700" />
                                </div>
                              )}
                              
                              {form.watch("mediaUrls").length > 1 && (
                                <div className="absolute bottom-4 left-0 right-0 flex justify-center gap-1.5">
                                  {form.watch("mediaUrls").slice(0, 5).map((_, i) => (
                                    <div key={i} className={cn("h-1.5 w-1.5 rounded-full", i === 0 ? "bg-blue-500" : "bg-white/40")} />
                                  ))}
                                </div>
                              )}
                              
                              {form.watch("mediaUrls").length > 1 && (
                                <div className="absolute top-4 right-4 bg-black/60 backdrop-blur-sm px-2.5 py-1 rounded-full text-[10px] font-black">
                                  1/{form.watch("mediaUrls").length}
                                </div>
                              )}
                            </>
                          ) : (
                            <ImageIcon className="h-16 w-16 text-white/10" />
                          )}
                        </div>
                        {/* Actions */}
                        <div className="p-4 space-y-3">
                          <div className="flex items-center justify-between">
                            <div className="flex items-center gap-4">
                              <div className="flex items-center gap-1">
                                <Heart className="w-6 h-6" />
                                {(watchLikes ?? 0) > 0 && (
                                  <span className="text-[10px] font-black">{watchLikes}</span>
                                )}
                              </div>
                              <div className="flex items-center gap-1">
                                <MessageCircle className="w-6 h-6" />
                                {(watchComments ?? 0) > 0 && (
                                  <span className="text-[10px] font-black">{watchComments}</span>
                                )}
                              </div>
                              <Send className="w-6 h-6" />
                            </div>
                            <Bookmark className="w-6 h-6" />
                          </div>
                          {(watchViews ?? 0) > 0 && (
                            <div className="flex items-center gap-1.5 text-[10px] font-black text-[#5A6070] uppercase">
                              <Eye className="w-3.5 h-3.5" />
                              {watchViews} visualizações
                            </div>
                          )}
                          <div className="text-[11px] leading-relaxed">
                            <span className="font-black mr-2">fightflow_ct</span>
                            <span className="text-[#B8BDC7]">{watchCaption || "Sua legenda aparecerá aqui..."}</span>
                          </div>
                          <div className="text-[9px] text-[#5A6070] font-black uppercase tracking-wider">Há 2 minutos</div>
                        </div>
                      </div>
                    </div>
                  </TabsContent>
                </div>

                {/* Side Info / Actions */}
                <div className="space-y-6">
                  <div className="bg-[#0B0D0F] p-8 rounded-[2rem] border border-[#2A2F36] space-y-8">

                    {(post || savedPostId) && (
                      <div className="space-y-4 pt-6 border-t border-[#2A2F36]">
                        <h3 className="text-[10px] font-black uppercase tracking-[0.2em] text-[#5A6070]">Ações Rápidas</h3>
                        <div className={`grid gap-3 ${post ? "grid-cols-2" : "grid-cols-1"}`}>
                          {post && (
                            <Button 
                              type="button"
                              variant="outline" 
                              onClick={() => { onDuplicate(post); onClose(); }}
                              className="bg-[#141820] border-[#2A2F36] hover:bg-[#1A1F26] text-[10px] font-black uppercase tracking-widest h-11 gap-2"
                            >
                              <Copy className="h-3.5 w-3.5" /> Duplicar
                            </Button>
                          )}
                          <Button 
                            type="button"
                            variant="outline" 
                            onClick={() => onDelete(savedPostId ?? post!.id)}
                            className="bg-[#141820] border-[#2A2F36] hover:bg-rose-500/10 hover:border-rose-500/50 hover:text-rose-500 text-[10px] font-black uppercase tracking-widest h-11 gap-2 transition-all"
                          >
                            <Trash2 className="h-3.5 w-3.5" /> Excluir
                          </Button>
                        </div>
                      </div>
                    )}

                    <p className="text-[10px] text-center text-[#5A6070] pt-6 border-t border-[#2A2F36] font-bold uppercase tracking-widest">
                      Alterações salvas automaticamente
                    </p>
                  </div>
                </div>
              </div>
            </Tabs>
          </div>
        </Form>
      </DialogContent>
    </Dialog>
  );
}

function PostMedia({ 
  url, 
  alt, 
  className, 
  token, 
  adminPassword 
}: { 
  url: string, 
  alt: string, 
  className?: string,
  token?: string,
  adminPassword?: string
}) {
  const isFullUrl = url.startsWith("http") || url.startsWith("blob:") || url.startsWith("data:");
  
  const storageUrl = useQuery(api.auth.getFileUrl, 
    !isFullUrl ? { storageId: url, token, adminPassword } : "skip"
  );

  const displayUrl = isFullUrl ? url : storageUrl;

  if (!displayUrl && !isFullUrl) {
    return (
      <div className={cn("w-full h-full flex items-center justify-center bg-slate-950", className)}>
        <Loader2 className="h-4 w-4 animate-spin text-slate-500" />
      </div>
    );
  }

  return (
    <img 
      src={displayUrl || ""} 
      alt={alt} 
      className={cn("w-full h-full object-cover", className)} 
      onError={(e) => {
        (e.target as HTMLImageElement).src = "https://images.unsplash.com/photo-1517836357463-d25dfeac3438?w=800&q=80";
      }}
    />
  );
}
