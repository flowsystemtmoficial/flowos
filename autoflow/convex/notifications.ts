import { v } from "convex/values";
import { mutation, query } from "./_generated/server";
import { getUserId } from "./utils";

export const get = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    
    return await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", user._id))
      .order("desc")
      .collect();
  },
});

export const getUnreadCount = query({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    
    const unread = await ctx.db
      .query("notifications")
      .withIndex("by_user_status", (q) => 
        q.eq("userId", user._id).eq("status", "unread")
      )
      .collect();
    
    return unread.length;
  },
});

export const markAsRead = mutation({
  args: { 
    token: v.string(),
    id: v.id("notifications"),
  },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    const notification = await ctx.db.get(args.id);
    
    if (!notification || notification.userId !== user._id) {
      throw new Error("Notificação não encontrada ou não autorizada");
    }
    
    await ctx.db.patch(args.id, { status: "read" });
  },
});

export const markAllAsRead = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    
    const unread = await ctx.db
      .query("notifications")
      .withIndex("by_user_status", (q) => 
        q.eq("userId", user._id).eq("status", "unread")
      )
      .collect();
    
    for (const notification of unread) {
      await ctx.db.patch(notification._id, { status: "read" });
    }
  },
});

export const clearAll = mutation({
  args: { token: v.string() },
  handler: async (ctx, args) => {
    const user = await getUserId(ctx, args.token);
    
    const notifications = await ctx.db
      .query("notifications")
      .withIndex("by_user", (q) => q.eq("userId", user._id))
      .collect();
    
    for (const notification of notifications) {
      await ctx.db.delete(notification._id);
    }
  },
});
