import { Project, SyntaxKind } from "ts-morph";
import * as path from "path";

async function main() {
  const project = new Project();
  const sourceFile = project.addSourceFileAtPath("students.ts");

  const groups: Record<string, string[]> = {
    registration: [
      "checkEmailAvailability",
      "createStudent",
      "registerFromInvite",
      "registerFromDomain",
      "updateStudentAvatarByStudentId",
      "removeStudentAvatarByStudentId",
      "updateStudent",
      "updateStudentStatus",
      "deactivateStudent",
      "getPublicRegistrationCancelContext",
      "rollbackPublicStudentRegistration",
      "deleteStudent",
      "updateMyFaceID",
      "completeStudentOnboarding",
      "bulkCreateStudents",
      "generatePublicStudentUploadUrl",
      "generatePublicStudentUploadUrlByInviteToken",
      "getCTDataByDomain"
    ],
    payments: [
      "applyCouponToStudent",
      "updatePaymentStatus",
      "updateDailySessionDates",
      "internalUpdatePaymentStatus",
      "approveCashPayment",
      "ensureMonthlyPayments",
      "generateNextMonthlyPayments",
      "syncStudentsWithPlan",
      "syncStudentsWithCategory"
    ],
    partnerships: [
      "convertToPartnership",
      "approvePartnership",
      "repairPartnershipPayments",
      "rejectPartnership"
    ],
    queries: [
      "getStudentByUserId",
      "listByCT",
      "listByCTPaginated",
      "listActiveByCT",
      "listLateByCT",
      "getOlderUnpaidMonthlyPayment",
      "listLateWithPayments",
      "listPendingWithPayments",
      "getById",
      "getMe",
      "searchByName",
      "listByCategory",
      "listByPaymentStatus"
    ],
    stats: [
      "countByCT",
      "countPendingCashApprovals",
      "getMonthRolloverHint",
      "getDashboardStats",
      "getSidebarFinanceSummary",
      "getLateStats"
    ]
  };

  const importDeclarations = sourceFile.getImportDeclarations().map(d => d.getText());
  const typeAliases = sourceFile.getTypeAliases().map(d => d.getText());
  const interfaces = sourceFile.getInterfaces().map(d => d.getText());
  const enums = sourceFile.getEnums().map(d => d.getText());

  // Also collect non-exported variables (helper functions, constants)
  const nonExportedVars = sourceFile.getVariableStatements()
    .filter(v => !v.hasExportKeyword())
    .map(v => v.getText());
  
  const nonExportedFuncs = sourceFile.getFunctions()
    .filter(f => !f.hasExportKeyword())
    .map(f => f.getText());

  const commonHeader = [
    ...importDeclarations,
    ...typeAliases,
    ...interfaces,
    ...enums,
    ...nonExportedVars,
    ...nonExportedFuncs
  ].join("\n\n");

  const exportedVars = sourceFile.getVariableStatements().filter(v => v.hasExportKeyword());
  
  // Track which exports we have moved
  const movedExports = new Set<string>();

  for (const [groupName, funcNames] of Object.entries(groups)) {
    const newFile = project.createSourceFile(`students/${groupName}.ts`, commonHeader, { overwrite: true });
    
    for (const funcName of funcNames) {
      const varStatement = exportedVars.find(v => {
        const decls = v.getDeclarations();
        return decls.length > 0 && decls[0].getName() === funcName;
      });
      if (varStatement) {
        newFile.addStatements("\n" + varStatement.getText());
        movedExports.add(funcName);
      } else {
        console.warn(`Function ${funcName} not found!`);
      }
    }
    
    // Fix unused imports using a quick heuristic (or just let tsc --noEmit check it later, ts-morph can fix it too)
    newFile.fixMissingImports();
    newFile.fixUnusedIdentifiers();
  }

  // Create queries.ts for any remaining exports
  const remainingExports = exportedVars.filter(v => {
    const decls = v.getDeclarations();
    return decls.length > 0 && !movedExports.has(decls[0].getName());
  });

  if (remainingExports.length > 0) {
    const newFile = project.createSourceFile(`students/others.ts`, commonHeader, { overwrite: true });
    for (const v of remainingExports) {
      newFile.addStatements("\n" + v.getText());
    }
    newFile.fixMissingImports();
    newFile.fixUnusedIdentifiers();
  }

  // Rewrite students.ts to export everything
  const exportsStatements = Object.keys(groups).map(g => `export * from "./students/${g}";`);
  if (remainingExports.length > 0) {
    exportsStatements.push(`export * from "./students/others";`);
  }
  
  // Save students.ts
  const newStudentsFile = project.createSourceFile("students_new.ts", exportsStatements.join("\n"), { overwrite: true });
  
  await project.save();
  console.log("Done extracting!");
}

main().catch(console.error);
