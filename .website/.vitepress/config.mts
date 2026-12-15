import { defineConfig } from 'vitepress'
import llmstxt from 'vitepress-plugin-llms'

const llmsDetails = [
  'Install: `dart pub add acanthis` (or `flutter pub add acanthis`). Single import: `import \'package:acanthis/acanthis.dart\';`.',
  '',
  'Core API on every `Schema<Input, Output>`: `parse`, `tryParse`, `validate`, `tryValidate` plus `*Async` counterparts.',
  'Avoid removed V1 APIs (`result.success`, `result.errors`, `AcanthisMap`, `AcanthisParseResult`); use `result.isValid`, `result.value`, and `result.issues.formatFields()` / `formatTree()` / `formatJson()` / `toTransport()`.',
  '',
  'Common gotchas:',
  '- `url(protocol: ...)` matches Dart `Uri.scheme` without `:` (`RegExp(r\'^https?$\')`, not `^https?:$`).',
  '- `.nullable()` object fields are still required unless listed in `.optionals([...])`.',
  '- `string().min()`/`.max()` count UTF-16 code units and are rejected by strict JSON Schema export.',
  '- `enumeration().exclude()` and `.extract()` return a fresh schema without prior checks or transforms.',
  '- Use `isoDate()` / `isoDateTime()` for strict calendar strings (`date()` returns `DateTime` and `DateTime.tryParse` overflows invalid dates like `2024-02-30`).',
  '- `card()` strips all non-digit characters before running the Luhn checksum.',
].join('\n')

export default defineConfig({
  title: 'Acanthis',
  description: 'Runtime validation for Dart and Flutter. Define reusable schemas, parse typed values, and report structured issues.',
  lastUpdated: true,
  head: [
    ['link', { rel: 'icon', type: 'image/png', sizes: '32x32', href: '/acanthis-icon-32x32.png' }],
    ['link', { rel: 'icon', type: 'image/png', sizes: '16x16', href: '/acanthis-icon-16x16.png' }],
  ],
  markdown: { theme: { light: 'github-light', dark: 'github-dark' } },
  themeConfig: {
    logo: { src: '/acanthis-logo.png', alt: '' },
    search: { provider: 'local' },
    nav: [
      { text: 'Guide', link: '/introduction', activeMatch: '^/(introduction|basic-usage|validation-results|error-customization|contextual-rules|live-validation|metadata|schema-registry|json-schema|open-api-schema|export-compatibility|seeded-mocking|analyzer-plugin|flutter-live-form|request-validation|env-config|schemas/(refinements|transformations|mocking))' },
      { text: 'Schemas', link: '/defining-schemas', activeMatch: '^/(defining-schemas|presence-and-defaults|branding|schemas/(strings|numbers|dart-types|objects|records|collections|nullable|instances|unions))' },
      { text: 'Playground', link: '/playground' },
      { text: '2.0 migration', link: '/migration-2' },
      { text: 'pub.dev', link: 'https://pub.dev/packages/acanthis' },
    ],
    outline: { level: [2, 3], label: 'On this page' },
    sidebar: [
      { text: 'Get started', items: [
        { text: 'Introduction & installation', link: '/introduction' },
        { text: 'Quick start', link: '/basic-usage' },
      ] },
      { text: 'Schemas', collapsed: false, items: [
        { text: 'Overview', link: '/defining-schemas' },
        { text: 'Strings', link: '/schemas/strings' },
        { text: 'Numbers, booleans & dates', link: '/schemas/numbers' },
        { text: 'Dart types', link: '/schemas/dart-types' },
        { text: 'Objects', link: '/schemas/objects' },
        { text: 'Records', link: '/schemas/records' },
        { text: 'Lists, sets & tuples', link: '/schemas/collections' },
        { text: 'Nullable values', link: '/schemas/nullable' },
        { text: 'Presence & defaults', link: '/presence-and-defaults' },
        { text: 'Instances & classes', link: '/schemas/instances' },
        { text: 'Branding', link: '/branding' },
        { text: 'Literals & unions', link: '/schemas/unions' },
      ] },
      { text: 'Validation', collapsed: false, items: [
        { text: 'Results & issues', link: '/validation-results' },
        { text: 'Messages & localization', link: '/error-customization' },
        { text: 'Custom validation', link: '/schemas/refinements' },
        { text: 'Transforms, coercion & pipes', link: '/schemas/transformations' },
        { text: 'Cross-field rules & context', link: '/contextual-rules' },
        { text: 'Live validation', link: '/live-validation' },
      ] },
      { text: 'Tools', collapsed: false, items: [
        { text: 'Metadata', link: '/metadata' },
        { text: 'Schema registries', link: '/schema-registry' },
        { text: 'JSON Schema', link: '/json-schema' },
        { text: 'OpenAPI', link: '/open-api-schema' },
        { text: 'Export compatibility', link: '/export-compatibility' },
        { text: 'Mock data', link: '/schemas/mocking' },
        { text: 'Seeded mocking', link: '/seeded-mocking' },
        { text: 'Analyzer plugin', link: '/analyzer-plugin' },
        { text: 'Wasm playground', link: '/playground' },
      ] },
      { text: 'Recipes', items: [
        { text: 'Flutter live form', link: '/flutter-live-form' },
        { text: 'API request validation', link: '/request-validation' },
        { text: 'App & env config', link: '/env-config' },
      ] },
      { text: 'Upgrade', items: [{ text: 'Migrating to 2.0', link: '/migration-2' }] },
    ],
    docFooter: { prev: 'Previous guide', next: 'Next guide' },
    footer: {
      copyright: 'Copyright © 2024–2026 Avesbox',
      message: 'Built by <a href="https://github.com/avesbox">Avesbox</a> · Made for Dart & Flutter',
    },
    socialLinks: [
      { icon: 'github', link: 'https://github.com/avesbox/acanthis' },
      { icon: 'discord', link: 'https://discord.gg/zydgnJ3ksJ' },
      { icon: 'x', link: 'https://x.com/avesboxx' },
      { icon: 'youtube', link: 'https://www.youtube.com/@avesbox' },
    ],
  },
  vite: {
    plugins: [
      llmstxt({
        domain: 'https://acanthis.dev',
        title: 'Acanthis',
        description: 'Runtime validation for Dart and Flutter (VM, AOT, Web, Wasm; Dart 3.13+).',
        details: llmsDetails,
        ignoreFiles: ['index.md', 'playground.md', 'public/*'],
      }),
    ],
  },
})
