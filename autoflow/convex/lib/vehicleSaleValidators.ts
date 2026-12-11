import { v } from "convex/values";

export const vehicleSaleStatusValidator = v.union(
  v.literal("active"),
  v.literal("completed"),
  v.literal("cancelled"),
);

export const vehicleInstallmentStatusValidator = v.union(
  v.literal("pending"),
  v.literal("paid"),
  v.literal("late"),
  v.literal("cancelled"),
);

export const vehiclePaymentMethodValidator = v.union(
  v.literal("pix"),
  v.literal("credit_card"),
  v.literal("debit_card"),
  v.literal("cash"),
  v.literal("bank_transfer"),
  v.literal("stripe"),
  v.literal("other"),
);
