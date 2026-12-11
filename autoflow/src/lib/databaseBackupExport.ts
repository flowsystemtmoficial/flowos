import JSZip from "jszip";
import type { ConvexReactClient } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";

const TABLE_PAGE_SIZE = 200;
const STORAGE_PAGE_SIZE = 50;

export type BackupExportProgress = {
  phase: "tables" | "storage" | "zip";
  current: number;
  total: number;
  label: string;
};

type StorageFileMeta = {
  _id: Id<"_storage">;
  _creationTime: number;
  contentType?: string;
  sha256: string;
  size: number;
};

export type BackupManifest = {
  version: 1;
  exportedAt: string;
  tableCount: number;
  totalDocuments: number;
  storageFileCount: number;
  tables: { name: string; documentCount: number }[];
};

function downloadBlob(blob: Blob, filename: string) {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  anchor.click();
  URL.revokeObjectURL(url);
}

type TableChunkResult = {
  page: Record<string, unknown>[];
  continueCursor: string;
  isDone: boolean;
};

type StoragePageResult = {
  page: StorageFileMeta[];
  continueCursor: string;
  isDone: boolean;
};

async function fetchAllTableDocuments(
  convex: ConvexReactClient,
  adminPassword: string,
  tableName: string,
): Promise<{ documents: Record<string, unknown>[]; count: number }> {
  const documents: Record<string, unknown>[] = [];
  let cursor: string | null = null;

  while (true) {
    const result: TableChunkResult = await convex.query(
      api.backup.exportTableChunk,
      {
        adminPassword,
        tableName,
        paginationOpts: { numItems: TABLE_PAGE_SIZE, cursor },
      },
    );

    documents.push(...result.page);
    if (result.isDone) break;
    cursor = result.continueCursor;
  }

  return { documents, count: documents.length };
}

async function fetchAllStorageFiles(
  convex: ConvexReactClient,
  adminPassword: string,
): Promise<StorageFileMeta[]> {
  const files: StorageFileMeta[] = [];
  let cursor: string | null = null;

  while (true) {
    const result: StoragePageResult = await convex.query(
      api.backup.listStoragePage,
      {
        adminPassword,
        paginationOpts: { numItems: STORAGE_PAGE_SIZE, cursor },
      },
    );

    files.push(...result.page);
    if (result.isDone) break;
    cursor = result.continueCursor;
  }

  return files;
}

export async function exportDatabaseBackup(
  convex: ConvexReactClient,
  adminPassword: string,
  onProgress?: (progress: BackupExportProgress) => void,
): Promise<void> {
  const tableNames = await convex.query(api.backup.listBackupTables, {
    adminPassword,
  });

  const zip = new JSZip();
  const tableStats: { name: string; documentCount: number }[] = [];
  let totalDocuments = 0;

  for (let i = 0; i < tableNames.length; i++) {
    const tableName = tableNames[i];
    onProgress?.({
      phase: "tables",
      current: i + 1,
      total: tableNames.length,
      label: `Exportando tabela ${tableName}…`,
    });

    const { documents, count } = await fetchAllTableDocuments(
      convex,
      adminPassword,
      tableName,
    );

    const jsonl = documents.map((doc) => JSON.stringify(doc)).join("\n");
    zip.file(`${tableName}/documents.jsonl`, jsonl || "");
    tableStats.push({ name: tableName, documentCount: count });
    totalDocuments += count;
  }

  const storageFiles = await fetchAllStorageFiles(convex, adminPassword);

  for (let i = 0; i < storageFiles.length; i++) {
    const file = storageFiles[i];
    onProgress?.({
      phase: "storage",
      current: i + 1,
      total: storageFiles.length,
      label: `Baixando arquivo ${i + 1} de ${storageFiles.length}…`,
    });

    const url = await convex.query(api.backup.getStorageBlobUrl, {
      adminPassword,
      storageId: file._id,
    });

    if (!url) continue;

    const response = await fetch(url);
    if (!response.ok) continue;

    const blob = await response.blob();
    zip.file(`_storage/${file._id}`, blob);
  }

  const storageJsonl = storageFiles
    .map((file) => JSON.stringify(file))
    .join("\n");
  zip.file("_storage/documents.jsonl", storageJsonl || "");

  const manifest: BackupManifest = {
    version: 1,
    exportedAt: new Date().toISOString(),
    tableCount: tableNames.length,
    totalDocuments,
    storageFileCount: storageFiles.length,
    tables: tableStats,
  };
  zip.file("manifest.json", JSON.stringify(manifest, null, 2));

  onProgress?.({
    phase: "zip",
    current: 1,
    total: 1,
    label: "Compactando arquivo ZIP…",
  });

  const zipBlob = await zip.generateAsync({
    type: "blob",
    compression: "DEFLATE",
    compressionOptions: { level: 6 },
  });

  const date = new Date().toISOString().slice(0, 10);
  downloadBlob(zipBlob, `fightflow-backup-${date}.zip`);

  localStorage.setItem("fightflow_last_backup_export", new Date().toISOString());
}

export function getLastBackupExportDate(): string | null {
  return localStorage.getItem("fightflow_last_backup_export");
}
