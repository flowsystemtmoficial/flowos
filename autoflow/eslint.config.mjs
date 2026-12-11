import convexPlugin from "@convex-dev/eslint-plugin";
import tseslint from "typescript-eslint";

export default tseslint.config(
  {
    ignores: ["convex/_generated/**", "dist/**", "node_modules/**", "**/*.test.ts"],
  },
  ...tseslint.configs.recommended,
  {
    files: ["convex/**/*.ts"],
    ignores: ["convex/_generated/**", "**/*.test.ts"],
    ...convexPlugin.configs.recommended[0],
    languageOptions: {
      parserOptions: {
        project: "./convex/tsconfig.json",
        tsconfigRootDir: import.meta.dirname,
      },
    },
    rules: {
      "@typescript-eslint/no-unused-vars": [
        "error",
        { argsIgnorePattern: "^_", varsIgnorePattern: "^_" },
      ],
      "@typescript-eslint/no-explicit-any": "warn",
    },
  },
);
