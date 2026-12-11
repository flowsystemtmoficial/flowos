import { Redirect, useRoute } from "wouter";
import { adminPath } from "@/lib/urls";

export function CrmLeadsListRedirect() {
  return <Redirect to={adminPath("/crm/leads")} />;
}

export function CrmLeadDetailRedirect() {
  const [, params] = useRoute("/admin/validacao/leads/:id");
  const id = params?.id;
  if (!id) return <Redirect to={adminPath("/crm/leads")} />;
  return <Redirect to={adminPath(`/crm/leads/${id}`)} />;
}

export function CrmCtDetailRedirect() {
  const [, params] = useRoute("/admin/crm/ct/:id");
  const id = params?.id;
  if (!id) return <Redirect to={adminPath("/crm/leads")} />;
  return <Redirect to={adminPath(`/crm/leads/${id}`)} />;
}
