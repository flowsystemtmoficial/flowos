import { motion } from "framer-motion";

const links = [
  { label: "O Método", href: "#metodo" },
  { label: "Modalidades", href: "#modalidades" },
  { label: "Planos", href: "#planos" },
  { label: "FAQ", href: "#faq" },
  { label: "Horários", href: "#horarios" },
];

export function Nav() {
  return (
    <motion.nav
      initial={{ y: -40, opacity: 0 }}
      animate={{ y: 0, opacity: 1 }}
      transition={{ duration: 0.8, delay: 0.2, ease: [0.16, 1, 0.3, 1] }}
      className="fixed top-0 z-50 flex w-full items-center justify-between px-6 py-6 mix-blend-difference md:px-8"
    >
      <a
        href="#topo"
        className="font-display text-2xl uppercase tracking-tight text-foreground"
      >
        Vortex<span className="text-ember">Lab</span>
      </a>

      <div className="hidden gap-8 text-xs font-bold uppercase tracking-widest md:flex">
        {links.map((link) => (
          <a
            key={link.href}
            href={link.href}
            className="text-foreground transition-colors hover:text-ember"
          >
            {link.label}
          </a>
        ))}
      </div>

      <a
        href="#matricula"
        className="bg-foreground px-6 py-2 text-xs font-bold uppercase tracking-tight text-onyx transition-colors hover:bg-ember hover:text-foreground"
      >
        Matricule-se
      </a>
    </motion.nav>
  );
}
