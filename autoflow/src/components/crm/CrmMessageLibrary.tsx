import { Copy } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { CRM_MESSAGE_TEMPLATES } from "@/lib/crm/messages";
import { useToast } from "@/hooks/use-toast";

export function CrmMessageLibrary() {
  const { toast } = useToast();

  const copy = (body: string) => {
    void navigator.clipboard.writeText(body);
    toast({ title: "Mensagem copiada" });
  };

  return (
    <div className="grid gap-4 md:grid-cols-2">
      {CRM_MESSAGE_TEMPLATES.map((tpl) => (
        <Card key={tpl.id}>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-base">{tpl.title}</CardTitle>
            <Button size="sm" variant="outline" onClick={() => copy(tpl.body)}>
              <Copy className="h-4 w-4 mr-1" />
              Copiar
            </Button>
          </CardHeader>
          <CardContent>
            <pre className="text-sm whitespace-pre-wrap font-sans text-muted-foreground">
              {tpl.body}
            </pre>
          </CardContent>
        </Card>
      ))}
    </div>
  );
}

