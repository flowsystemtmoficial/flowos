export function getOpemOrganizationSlug() {
  return (
    process.env.OPEM_ORGANIZATION_SLUG ||
    process.env.NEXT_PUBLIC_OPEM_ORGANIZATION_SLUG ||
    "opemitapipoca"
  );
}
