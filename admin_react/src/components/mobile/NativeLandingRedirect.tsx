import { useEffect, useState } from "react";
import { Redirect } from "wouter";
import { isNativeWelcomeDone } from "@/lib/mobile-first-launch";
import { PageLoader } from "@/router/PageLoader";

export function NativeLandingRedirect() {
  const [target, setTarget] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;

    void isNativeWelcomeDone().then((done) => {
      if (!cancelled) {
        setTarget(done ? "/login" : "/bem-vindo");
      }
    });

    return () => {
      cancelled = true;
    };
  }, []);

  if (!target) {
    return <PageLoader />;
  }

  return <Redirect to={target} />;
}
