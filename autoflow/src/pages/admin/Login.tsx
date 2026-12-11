import React, { useState } from "react";
import { useLocation } from "wouter";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Label } from "@/components/ui/label";
import { useToast } from "@/hooks/use-toast";
import { Loader2 } from "lucide-react";
import { PlatformLogo } from "@/components/brand/PlatformLogo";
import { adminPath } from "@/lib/urls";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import * as z from "zod";
import { Form, FormControl, FormField, FormItem, FormLabel, FormMessage } from "@/components/ui/form";

const adminLoginSchema = z.object({
  password: z.string().min(1, "A senha é obrigatória"),
});

type AdminLoginFormValues = z.infer<typeof adminLoginSchema>;

export default function AdminLogin() {
  const [isLoading, setIsLoading] = useState(false);
  const [, setLocation] = useLocation();
  const { toast } = useToast();
  const { login, isAdminAuthenticated } = useAdminAuth();

  const form = useForm<AdminLoginFormValues>({
    resolver: zodResolver(adminLoginSchema),
    defaultValues: {
      password: "",
    },
  });

  React.useEffect(() => {
    if (isAdminAuthenticated) {
      setLocation(adminPath("/crm"));
    }
  }, [isAdminAuthenticated, setLocation]);

  const onSubmit = async (values: AdminLoginFormValues) => {
    setIsLoading(true);
    // Simulate a small delay for better UX
    await new Promise(resolve => setTimeout(resolve, 500));
    
    const success = await login(values.password);

    if (success) {
      toast({
        title: "Acesso administrativo concedido",
        description: "Bem-vindo ao painel de controle.",
      });
      setLocation(adminPath("/crm"));
    } else {
      toast({
        variant: "destructive",
        title: "Acesso negado",
        description: "Senha administrativa incorreta.",
      });
      form.reset();
    }
    setIsLoading(false);
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-slate-950 p-4 animate-in fade-in duration-500">
      <div className="absolute inset-0 bg-[radial-gradient(circle_at_50%_50%,rgba(50,50,150,0.1),transparent)] pointer-events-none" />
      <Card className="w-full max-w-md border-blue-500/20 shadow-2xl bg-slate-900/50 backdrop-blur-sm">
        <CardHeader className="text-center space-y-2">
          <div className="mx-auto w-fit">
            <PlatformLogo variant="full" height={40} />
          </div>
          <CardTitle className="text-2xl font-bold tracking-tight text-white pt-2">
            Painel administrativo
          </CardTitle>
          <CardDescription className="text-slate-400">
            Acesso restrito. Insira a senha mestra.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <Form {...form}>
            <form onSubmit={form.handleSubmit(onSubmit)} className="space-y-6">
              <FormField
                control={form.control}
                name="password"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel className="text-slate-300">Senha de Administrador</FormLabel>
                    <FormControl>
                      <Input 
                        type="password" 
                        placeholder="••••••••" 
                        {...field} 
                        autoComplete="current-password"
                        className="bg-slate-800 border-slate-700 text-white focus-visible:ring-blue-500 h-12"
                      />
                    </FormControl>
                    <FormMessage />
                  </FormItem>
                )}
              />
              <Button 
                type="submit" 
                className="w-full bg-blue-600 hover:bg-blue-700 text-white font-bold h-12 transition-all active:scale-[0.98]"
                disabled={isLoading}
              >
                {isLoading ? (
                  <>
                    <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                    Validando...
                  </>
                ) : (
                  "Autenticar"
                )}
              </Button>
            </form>
          </Form>
        </CardContent>
      </Card>
    </div>
  );
}
