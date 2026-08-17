import { Project } from "ts-morph";

async function main() {
  const project = new Project();
  const sourceFile = project.addSourceFileAtPath("events.ts");

  const groups: Record<string, string[]> = {
    registration: [
      "listRegistrations",
      "updateRegistrationPhoto",
      "approveRegistration",
      "rejectRegistration",
      "restoreRegistration",
      "deleteRegistration",
      "registerStudentByAdmin",
      "checkInRegistration",
      "setCompetitionResult",
      "updateRegistrationName",
      "registerInternal",
      "cancelMyRegistration",
      "registerPublic",
      "getRegistrationPublic",
      "findByCheckInToken"
    ],
    graduations: [
      "listEligibleStudentsForGraduation",
      "listGraduationsByEvent",
      "addGraduation",
      "removeGraduation"
    ],
    management: [
      "createEvent",
      "updateEvent",
      "publishEvent",
      "cancelEvent",
      "completeEvent",
      "deleteEvent",
      "generateTournamentBracket",
      "setMatchResult",
      "approveEventCashPayment"
    ],
    queries: [
      "listByCT",
      "getById",
      "getEventStats",
      "listMyEvents",
      "listPublicByCt",
      "getPublicBySlug",
      "getPublicFileUrl"
    ],
    internal: [
      "sendEventReminders",
      "internalGetEvent",
      "internalGetRegistration",
      "internalAttachPaymentToRegistration",
      "internalMarkRegistrationPaid"
    ]
  };

  const importDeclarations = sourceFile.getImportDeclarations().map(d => d.getText());
  const typeAliases = sourceFile.getTypeAliases().map(d => d.getText());
  const interfaces = sourceFile.getInterfaces().map(d => d.getText());
  const enums = sourceFile.getEnums().map(d => d.getText());

  const nonExportedVars = sourceFile.getVariableStatements()
    .filter(v => !v.hasExportKeyword())
    .map(v => v.getText());
  
  const nonExportedFuncs = sourceFile.getFunctions()
    .filter(f => !f.hasExportKeyword())
    .map(f => f.getText());

  // Also include exported variables that are NOT part of groups (e.g. validators)
  const exportedVarsAll = sourceFile.getVariableStatements().filter(v => v.hasExportKeyword());
  
  const validators = exportedVarsAll.filter(v => {
    const text = v.getText();
    return text.includes("Validator = ");
  }).map(v => v.getText());

  const commonHeader = [
    ...importDeclarations,
    ...typeAliases,
    ...interfaces,
    ...enums,
    ...validators,
    ...nonExportedVars,
    ...nonExportedFuncs
  ].join("\n\n");

  const exportedVars = exportedVarsAll.filter(v => !v.getText().includes("Validator = "));
  const movedExports = new Set<string>();

  for (const [groupName, funcNames] of Object.entries(groups)) {
    const newFile = project.createSourceFile(`events/${groupName}.ts`, commonHeader, { overwrite: true });
    
    for (const funcName of funcNames) {
      const varStatement = exportedVars.find(v => {
        const decls = v.getDeclarations();
        return decls.length > 0 && decls[0].getName() === funcName;
      });
      if (varStatement) {
        newFile.addStatements("\n" + varStatement.getText());
        movedExports.add(funcName);
      } else {
        console.warn(`Function ${funcName} not found in events.ts!`);
      }
    }
    newFile.fixMissingImports();
    newFile.fixUnusedIdentifiers();
  }

  const remainingExports = exportedVars.filter(v => {
    const decls = v.getDeclarations();
    return decls.length > 0 && !movedExports.has(decls[0].getName());
  });

  if (remainingExports.length > 0) {
    const newFile = project.createSourceFile(`events/others.ts`, commonHeader, { overwrite: true });
    for (const v of remainingExports) {
      newFile.addStatements("\n" + v.getText());
    }
    newFile.fixMissingImports();
    newFile.fixUnusedIdentifiers();
  }

  const exportsStatements = [
    // Export validators first
    ...validators.map(v => v.match(/export const (\w+) /)?.[1]).filter(Boolean).map(name => `export { ${name} } from "./events/validators";`),
    ...Object.keys(groups).map(g => `export * from "./events/${g}";`)
  ];
  if (remainingExports.length > 0) {
    exportsStatements.push(`export * from "./events/others";`);
  }
  
  // We need to output validators to their own file
  if (validators.length > 0) {
    const valFile = project.createSourceFile(`events/validators.ts`, [...importDeclarations, ...typeAliases, ...validators].join("\n\n"), { overwrite: true });
    valFile.fixMissingImports();
    valFile.fixUnusedIdentifiers();
  }

  const newEventsFile = project.createSourceFile("events_new.ts", exportsStatements.join("\n"), { overwrite: true });
  await project.save();
  console.log("Done extracting events!");
}

main().catch(console.error);
