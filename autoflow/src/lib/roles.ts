export type AppRole = "admin" | "user" | "instructor" | "broker" | "client";

export function isAdminRole(role?: string): boolean {
  return role === "admin";
}

export function isBrokerRole(role?: string): boolean {
  return role === "instructor" || role === "broker";
}

export function isClientRole(role?: string): boolean {
  return role === "user" || role === "client";
}
