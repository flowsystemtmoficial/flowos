import { CrmMessageLibrary } from "@/components/crm/CrmMessageLibrary";

export default function CrmMessages() {
  return (
    <div className="p-6 space-y-6 max-w-6xl mx-auto">
      <div>
        <h1 className="text-2xl font-bold">Biblioteca de mensagens</h1>
        <p className="text-muted-foreground text-sm">
          Copie com um clique e cole no WhatsApp do lead.
        </p>
      </div>
      <CrmMessageLibrary />
    </div>
  );
}



