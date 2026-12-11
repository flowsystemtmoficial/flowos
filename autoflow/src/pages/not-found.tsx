import { Card, CardContent } from "@/components/ui/card";
import { AlertCircle, ArrowLeft, Home } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Link } from "wouter";
import { motion } from "framer-motion";
import { PlatformLogo } from "@/components/brand/PlatformLogo";

export default function NotFound() {
  return (
    <div className="min-h-screen w-full flex items-center justify-center bg-[#0D1016] p-4">
      <motion.div
        initial={{ opacity: 0, scale: 0.95 }}
        animate={{ opacity: 1, scale: 1 }}
        transition={{ duration: 0.3 }}
        className="w-full max-w-lg"
      >
        <Card className="bg-[#171A1F] border-[#2A2F36] shadow-2xl overflow-hidden">
          <CardContent className="pt-12 pb-12 px-8 flex flex-col items-center text-center">
            <div className="mb-8">
              <PlatformLogo variant="full" height={40} />
            </div>
            <div className="w-24 h-24 bg-primary/10 rounded-full flex items-center justify-center text-primary mb-8 relative">
              <AlertCircle className="w-12 h-12 relative z-10" />
              <div className="absolute inset-0 bg-primary/20 rounded-full animate-ping opacity-20" />
            </div>

            <h1 className="text-4xl font-black text-white mb-4 tracking-tight">404</h1>
            <h2 className="text-2xl font-bold text-white mb-4">Página não encontrada</h2>
            
            <p className="text-[#B8BDC7] mb-10 max-w-sm leading-relaxed">
              O conteúdo que você está procurando não existe ou foi movido para um novo endereço.
            </p>

            <div className="flex flex-col sm:flex-row gap-4 w-full justify-center">
              <Link href="/">
                <Button className="bg-gradient-gold hover:brightness-110 text-white font-bold h-12 px-8 gap-2 w-full sm:w-auto">
                  <Home className="w-4 h-4" />
                  Ir para o Início
                </Button>
              </Link>
              
              <Button 
                variant="outline" 
                onClick={() => window.history.back()}
                className="border-[#2A2F36] text-white hover:bg-[#2A2F36] h-12 px-8 gap-2 w-full sm:w-auto font-bold"
              >
                <ArrowLeft className="w-4 h-4" />
                Voltar
              </Button>
            </div>
          </CardContent>
          
          <div className="bg-[#1C2128] py-4 border-t border-[#2A2F36] flex justify-center">
             <p className="text-[10px] text-[#6A7180] font-bold uppercase tracking-[0.2em]">
               AutoFlow • Gestão de Veículos
             </p>
          </div>
        </Card>
      </motion.div>
    </div>
  );
}
