import { v } from "convex/values";
import { paginationOptsValidator } from "convex/server";
import { query, type QueryCtx } from "./_generated/server";
import type { Id, TableNames } from "./_generated/dataModel";
import { assertPlatformAdminAccess } from "./utils";
import {
  BACKUP_TABLES,
  isBackupTableName,
  type BackupTableName,
} from "./lib/backupTables";

const COUNT_PAGE_SIZE = 500;
const EXPORT_PAGE_SIZE = 200;

async function countDocumentsInTable(
  ctx: QueryCtx,
  tableName: BackupTableName,
): Promise<number> {
  let count = 0;
  let cursor: string | null = null;
  while (true) {
    const result = await ctx.db
      .query(tableName as TableNames)
      .paginate({ numItems: COUNT_PAGE_SIZE, cursor });
    count += result.page.length;
    if (result.isDone) break;
    cursor = result.continueCursor;
  }
  return count;
}

async function countStorageFiles(ctx: QueryCtx): Promise<number> {
  let count = 0;
  let cursor: string | null = null;
  while (true) {
    const result = await ctx.db.system
      .query("_storage")
      .paginate({ numItems: COUNT_PAGE_SIZE, cursor });
    count += result.page.length;
    if (result.isDone) break;
    cursor = result.continueCursor;
  }
  return count;
}

export const listBackupTables = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);
    return [...BACKUP_TABLES];
  },
});

export const getOverview = query({
  args: { adminPassword: v.string() },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const tables: { name: BackupTableName; count: number }[] = [];
    let totalDocuments = 0;

    for (const tableName of BACKUP_TABLES) {
      const count = await countDocumentsInTable(ctx, tableName);
      tables.push({ name: tableName, count });
      totalDocuments += count;
    }

    const storageFileCount = await countStorageFiles(ctx);

    return {
      tables,
      totalDocuments,
      tableCount: BACKUP_TABLES.length,
      storageFileCount,
      generatedAt: Date.now(),
    };
  },
});

export const exportTableChunk = query({
  args: {
    adminPassword: v.string(),
    tableName: v.string(),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    if (!isBackupTableName(args.tableName)) {
      throw new Error(`Tabela inválida para exportação: ${args.tableName}`);
    }

    const paginationOpts = {
      ...args.paginationOpts,
      numItems: Math.min(args.paginationOpts.numItems, EXPORT_PAGE_SIZE),
    };

    const result = await ctx.db
      .query(args.tableName as TableNames)
      .paginate(paginationOpts);

    return {
      page: result.page.map((doc) => ({ ...doc })),
      continueCursor: result.continueCursor,
      isDone: result.isDone,
    };
  },
});

export const listStoragePage = query({
  args: {
    adminPassword: v.string(),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);

    const paginationOpts = {
      ...args.paginationOpts,
      numItems: Math.min(args.paginationOpts.numItems, EXPORT_PAGE_SIZE),
    };

    const result = await ctx.db.system
      .query("_storage")
      .paginate(paginationOpts);

    return {
      page: result.page.map((file) => ({
        _id: file._id as Id<"_storage">,
        _creationTime: file._creationTime,
        contentType: file.contentType,
        sha256: file.sha256,
        size: file.size,
      })),
      continueCursor: result.continueCursor,
      isDone: result.isDone,
    };
  },
});

export const getStorageBlobUrl = query({
  args: {
    adminPassword: v.string(),
    storageId: v.id("_storage"),
  },
  handler: async (ctx, args) => {
    await assertPlatformAdminAccess(ctx, args.adminPassword);
    return await ctx.storage.getUrl(args.storageId);
  },
});
