type LegalRegistrationConsentProps = {
  submitLabel?: string;
  purposeText?: string;
};

export function LegalRegistrationConsent({
  submitLabel = "Finalizar Cadastro",
  purposeText = "matrícula e gestão",
}: LegalRegistrationConsentProps) {
  return (
    <div className="pt-2 text-[10px] text-muted-foreground bg-muted/30 p-4 rounded-xl border border-border">
      <p className="leading-relaxed font-medium text-center">
        Ao clicar em <strong className="text-foreground">{submitLabel}</strong>, você declara que
        leu e aceita os{" "}
        <a
          href="/termos"
          target="_blank"
          rel="noopener noreferrer"
          className="text-foreground font-bold underline decoration-orange-500/30 hover:text-orange-500"
        >
          Termos de Uso
        </a>{" "}
        e a{" "}
        <a
          href="/privacidade"
          target="_blank"
          rel="noopener noreferrer"
          className="text-foreground font-bold underline decoration-orange-500/30 hover:text-orange-500"
        >
          Política de Privacidade
        </a>
        , em conformidade com a <strong className="text-orange-500">LGPD</strong>. Seus dados serão
        utilizados exclusivamente para fins de {purposeText}.
      </p>
    </div>
  );
}
