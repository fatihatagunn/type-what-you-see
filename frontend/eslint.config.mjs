import nextVitals from "eslint-config-next/core-web-vitals";
import nextTs from "eslint-config-next/typescript";

const FIRESTORE_WRITES = [
  "setDoc",
  "addDoc",
  "updateDoc",
  "deleteDoc",
  "writeBatch",
  "runTransaction",
];

// Raw colours bypass the design tokens (spec §8.2): hex literals, rgb()/hsl() and
// Tailwind's built-in palette or arbitrary colour values in class names.
const RAW_COLOUR =
  "#[0-9a-fA-F]{3,8}\\b|\\brgba?\\(|\\bhsla?\\(|\\b(?:bg|text|border|ring|fill|stroke|from|via|to|outline|shadow|decoration|accent|caret)-(?:\\[#|(?:slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose|black|white)\\b)";

const noRawColour = [
  "error",
  {
    selector: `Literal[value=/${RAW_COLOUR}/]`,
    message: "Use design tokens (globals.css), not raw colours.",
  },
  {
    selector: `TemplateElement[value.raw=/${RAW_COLOUR}/]`,
    message: "Use design tokens (globals.css), not raw colours.",
  },
];

const eslintConfig = [
  ...nextVitals,
  ...nextTs,
  {
    ignores: [".next/**", "out/**", "node_modules/**", "next-env.d.ts", "src/lib/api/schema.d.ts"],
  },
  {
    files: ["**/*.{ts,tsx}"],
    rules: {
      "react/no-danger": "error",
      "no-restricted-syntax": noRawColour,
      // Only src/lib/realtime/ may use Firestore, and nothing may write (spec §7.5.1).
      "no-restricted-imports": [
        "error",
        {
          paths: [
            {
              name: "firebase/firestore",
              message: "Use the read-only hooks in src/lib/realtime/.",
            },
            {
              name: "firebase/firestore/lite",
              message: "Use the read-only hooks in src/lib/realtime/.",
            },
          ],
        },
      ],
    },
  },
  {
    files: ["src/lib/realtime/**/*.{ts,tsx}"],
    rules: {
      "no-restricted-imports": [
        "error",
        {
          paths: [
            {
              name: "firebase/firestore",
              importNames: FIRESTORE_WRITES,
              message: "Clients never write to Firestore; go through the API.",
            },
            { name: "firebase/firestore/lite", message: "Use firebase/firestore listeners." },
          ],
        },
      ],
    },
  },
];

export default eslintConfig;
