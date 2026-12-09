<script setup>
import { ref } from "vue";

const tabs = [
  {
    id: "branding",
    number: "01",
    label: "Typed values",
    eyebrow: "TYPE SAFETY",
    title: "Stop passing raw strings around.",
    description:
      "Turn validated input straight into distinct Dart types like Email or UserId. You get compile-time safety without wrapper overhead, while keeping the same field errors, mocks, and exports.",
    points: [
      "No extra runtime allocation when using Dart extension types",
      "Failed checks keep the original field path and error message",
      "Works with mock generation and OpenAPI or JSON Schema exports",
    ],
    links: [
      { text: "Read about branding", href: "/branding.html", primary: true },
    ],
    file: "branding.dart",
    tag: "EXTENSION TYPES",
  },
  {
    id: "analyzer",
    number: "02",
    label: "Editor checks",
    eyebrow: "ANALYZER'S PLUGIN",
    title: "Catch schema mistakes while you write.",
    description:
      "Install the optional Analyzer's plugin to get warnings right in your editor, with no build_runner step. Spot missing keys, typos in field names, or sync calls on async schemas before running your code.",
    points: [
      "Flags missing required keys, unknown field names, and conflicting rules",
      "Quick fixes fill in missing keys or switch to async validation",
      "Generates and keeps typed DTOs in sync with your object schemas",
    ],
    links: [
      {
        text: "Set up the Analyzer's plugin",
        href: "/analyzer-plugin.html",
        primary: true,
      },
    ],
    file: "signup.dart",
    tag: "ANALYZER'S PLUGIN",
  },
  {
    id: "contracts",
    number: "03",
    label: "Shared contracts",
    eyebrow: "OPENAPI & JSON SCHEMA",
    title: "Share schemas across modules and APIs.",
    description:
      "Keep common schemas in one registry and export clean OpenAPI 3.1 or JSON Schema files with shared references instead of copies. You can also import existing specs back into Dart.",
    points: [
      "Look up shared schemas across modules with full type safety",
      "Export separate request and response schemas with shared references",
      "Import external OpenAPI or JSON Schema specs into Acanthis",
    ],
    links: [
      {
        text: "Schema registries",
        href: "/schema-registry.html",
        primary: true,
      },
      { text: "OpenAPI 3.1", href: "/open-api-schema.html", primary: false },
    ],
    file: "contracts.dart",
    tag: "OPENAPI 3.1 & JSON SCHEMA",
  },
  {
    id: "workflows",
    number: "04",
    label: "Rules, i18n & mocks",
    eyebrow: "EVERYDAY WORKFLOWS",
    title: "Cross-field rules, translations, and test data.",
    description:
      "Check fields that depend on each other, translate errors into another language without validating again, send lightweight error payloads to a client, and create repeatable fixtures for tests.",
    points: [
      "Compare related fields or require fields conditionally",
      "Format errors in multiple languages or send them over an API",
      "Generate repeatable, valid test data from any schema",
    ],
    links: [
      {
        text: "Cross-field rules",
        href: "/contextual-rules.html",
        primary: true,
      },
      {
        text: "Localization",
        href: "/error-customization.html",
        primary: false,
      },
      { text: "Seeded mocking", href: "/seeded-mocking.html", primary: false },
    ],
    file: "workflows.dart",
    tag: "RULES · I18N · MOCKS",
  },
];

const activeId = ref(tabs[0].id);
const tabRefs = ref([]);

function activeTab() {
  return tabs.find((tab) => tab.id === activeId.value) ?? tabs[0];
}

function selectByIndex(index) {
  const normalized = (index + tabs.length) % tabs.length;
  activeId.value = tabs[normalized].id;
  tabRefs.value[normalized]?.focus();
}

function onTabKeydown(event, index) {
  if (event.key === "ArrowRight") {
    event.preventDefault();
    selectByIndex(index + 1);
  } else if (event.key === "ArrowLeft") {
    event.preventDefault();
    selectByIndex(index - 1);
  } else if (event.key === "Home") {
    event.preventDefault();
    selectByIndex(0);
  } else if (event.key === "End") {
    event.preventDefault();
    selectByIndex(tabs.length - 1);
  }
}
</script>

<template>
  <section class="feature-showcase" aria-labelledby="showcase-title">
    <div class="showcase-header">
      <p class="eyebrow">MORE THAN VALIDATION</p>
      <h2 id="showcase-title">One schema.<br /><em>Many uses.</em></h2>
      <p class="showcase-intro">
        The same schema that checks your input can return typed values, warn you
        in your editor, generate API specs, and create test data across Dart VM,
        AOT, Web, and Wasm.
      </p>
    </div>

    <div class="tab-bar" role="tablist" aria-label="Acanthis capabilities">
      <button
        v-for="(tab, index) in tabs"
        :key="tab.id"
        :id="`tab-${tab.id}`"
        ref="tabRefs"
        type="button"
        role="tab"
        class="tab-button"
        :aria-selected="activeId === tab.id"
        :aria-controls="`panel-${tab.id}`"
        :tabindex="activeId === tab.id ? 0 : -1"
        @click="activeId = tab.id"
        @keydown="onTabKeydown($event, index)"
      >
        <span class="tab-number">{{ tab.number }}</span>
        <span class="tab-label">{{ tab.label }}</span>
      </button>
    </div>

    <div
      :id="`panel-${activeTab().id}`"
      class="showcase-body"
      role="tabpanel"
      :aria-labelledby="`tab-${activeTab().id}`"
    >
      <div class="showcase-copy">
        <p class="eyebrow">{{ activeTab().eyebrow }}</p>
        <h3>{{ activeTab().title }}</h3>
        <p class="copy-description">{{ activeTab().description }}</p>
        <ul class="copy-points">
          <li v-for="point in activeTab().points" :key="point">{{ point }}</li>
        </ul>
        <div class="copy-links">
          <a
            v-for="link in activeTab().links"
            :key="link.href"
            :href="link.href"
            :class="{ 'secondary-link': !link.primary }"
          >
            {{ link.text }}
            <span aria-hidden="true">{{ link.primary ? "↗" : "→" }}</span>
          </a>
        </div>
      </div>

      <div class="showcase-panel">
        <div class="panel-heading">
          <span class="panel-dot" aria-hidden="true"></span>
          <span class="panel-file">{{ activeTab().file }}</span>
          <span class="panel-tag">{{ activeTab().tag }}</span>
        </div>

        <!-- Tab 1: Branding -->
        <template v-if="activeId === 'branding'">
          <pre
            class="code-surface"
          ><code><span class="tok-kw">extension type const</span> <span class="tok-type">Email</span>._(<span class="tok-type">String</span> value) {}
<span class="tok-kw">extension type const</span> <span class="tok-type">UserId</span>._(<span class="tok-type">String</span> value) {}

<span class="tok-kw">final</span> emailSchema = <span class="tok-fn">string</span>().<span class="tok-fn">trim</span>().<span class="tok-fn">email</span>()
    .<span class="tok-fn">brand</span>(<span class="tok-type">Email</span>._, name: <span class="tok-str">'Email'</span>);

<span class="tok-kw">final</span> <span class="tok-type">Email</span> email = emailSchema.<span class="tok-fn">parse</span>(<span class="tok-str">' ada@example.com '</span>);
<span class="tok-cm">// sendWelcome(email, userId);  // Compile-time error</span></code></pre>
          <div class="panel-footer">
            <div class="footer-heading">
              <span>TYPE SAFETY</span>
              <span class="status-good">Zero overhead</span>
            </div>
            <div class="brand-compare">
              <code>Email</code>
              <span class="brand-neq" aria-hidden="true">≠</span>
              <code>UserId</code>
              <span class="footer-note"
                >Different types at compile time, plain <code>String</code> at
                runtime.</span
              >
            </div>
          </div>
        </template>

        <!-- Tab 2: Analyzer Plugin -->
        <template v-else-if="activeId === 'analyzer'">
          <pre
            class="code-surface"
          ><code><span class="tok-kw">final</span> account = <span class="tok-fn">object</span>({
  <span class="tok-str">'name'</span>: <span class="tok-fn">string</span>().<span class="tok-fn">min</span>(<span class="tok-num">2</span>),
  <span class="tok-str">'email'</span>: <span class="tok-fn">string</span>().<span class="tok-fn">email</span>(),
});

account.<span class="tok-fn">parse</span>(<span class="tok-squiggle">{<span class="tok-str">'name'</span>: <span class="tok-str">'Ada'</span>}</span>);</code></pre>
          <div class="panel-footer diagnostic-footer">
            <div class="footer-heading">
              <span class="diag-code">invalid_literal_schema_input</span>
              <span class="status-warn">Warning</span>
            </div>
            <p class="diag-message">
              Missing required schema key <code>'email'</code>.
            </p>
            <div class="assist-chips">
              <span class="assist-chip"
                >Quick fix: Fill missing schema keys</span
              >
              <span class="assist-chip">Assist: Generate AccountDto</span>
            </div>
          </div>
        </template>

        <!-- Tab 3: Schema Registries & Contracts -->
        <template v-else-if="activeId === 'contracts'">
          <pre
            class="code-surface"
          ><code><span class="tok-kw">const</span> orderKey = <span class="tok-type">SchemaKey</span>&lt;<span class="tok-type">Map</span>&lt;<span class="tok-type">String</span>, <span class="tok-type">Object</span>?&gt;, <span class="tok-type">ObjectSchema</span>&gt;(
  <span class="tok-str">'commerce.order.v1'</span>,
);

<span class="tok-kw">final</span> openApi = registry.<span class="tok-fn">exportOpenApiComponents</span>(
  mode: <span class="tok-type">AcanthisSchemaMode</span>.input,
  roots: [orderKey],
);</code></pre>
          <div class="panel-footer">
            <div class="footer-heading">
              <span>SHARED OUTPUT</span>
              <span class="status-good">No duplicate definitions</span>
            </div>
            <pre
              class="mini-output"
            ><code><span class="tok-str">"billing"</span>: { <span class="tok-str">"$ref"</span>: <span class="tok-str">"#/components/schemas/common.address.v1"</span> }</code></pre>
            <p class="footer-caption">
              Only referenced schemas are included. You can also import existing
              OpenAPI or JSON Schema specs.
            </p>
          </div>
        </template>

        <!-- Tab 4: Rules, i18n & Seeded Mocks -->
        <template v-else>
          <pre
            class="code-surface"
          ><code><span class="tok-cm">// Compare related fields</span>
signup.<span class="tok-fn">checkFields</span>([<span class="tok-str">'password'</span>, <span class="tok-str">'confirm'</span>], at: <span class="tok-str">'confirm'</span>, ...);

<span class="tok-cm">// Translate errors or send them to a client</span>
issues.<span class="tok-fn">formatFields</span>(catalog: <span class="tok-type">AcanthisMessageCatalogs</span>.italian);
issues.<span class="tok-fn">toTransport</span>();

<span class="tok-cm">// Repeatable test data</span>
<span class="tok-kw">final</span> sample = account.<span class="tok-fn">mockSeeded</span>(seed: <span class="tok-num">42</span>);</code></pre>
          <div class="panel-footer">
            <div class="footer-heading">
              <span>BUILT IN</span>
              <span class="status-good">VM · AOT · Web · Wasm</span>
            </div>
            <div class="assist-chips">
              <span class="assist-chip">Cross-field &amp; conditional rules</span>
              <span class="assist-chip">English &amp; Italian built in</span>
              <span class="assist-chip">Repeatable test data</span>
            </div>
          </div>
        </template>
      </div>
    </div>
  </section>
</template>

<style scoped>
.feature-showcase {
  padding: 72px 0 80px;
  border-top: 1px solid var(--vp-c-divider);
}
.eyebrow {
  color: var(--vp-c-brand-1);
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.13em;
}
.showcase-header h2 {
  margin: 18px 0 16px;
  font: 400 clamp(34px, 3.8vw, 48px) / 1.12 Georgia, serif;
  letter-spacing: -0.035em;
}
.showcase-header h2 em {
  color: var(--vp-c-brand-1);
  font-weight: 400;
}
.showcase-intro {
  max-width: 580px;
  color: var(--vp-c-text-2);
  font-size: 16px;
  line-height: 1.75;
}

.tab-bar {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 10px;
  margin: 36px 0 40px;
}
.tab-button {
  display: flex;
  align-items: baseline;
  gap: 10px;
  padding: 14px 16px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 8px;
  background: var(--vp-c-bg-elv);
  color: var(--vp-c-text-2);
  text-align: left;
  cursor: pointer;
  transition: border-color 0.15s, background 0.15s, color 0.15s;
}
.tab-button:hover {
  border-color: var(--vp-c-brand-1);
  color: var(--vp-c-text-1);
}
.tab-button[aria-selected="true"] {
  border-color: var(--vp-c-brand-1);
  background: var(--vp-c-brand-soft);
  color: var(--vp-c-text-1);
}
.tab-number {
  font-size: 10px;
  font-weight: 700;
  letter-spacing: 0.1em;
  color: var(--vp-c-text-3);
}
.tab-button[aria-selected="true"] .tab-number {
  color: var(--vp-c-brand-1);
}
.tab-label {
  font-size: 14px;
  font-weight: 600;
  letter-spacing: -0.015em;
}

.showcase-body {
  display: grid;
  grid-template-columns: 0.85fr 1.15fr;
  gap: 56px;
  align-items: center;
}
.showcase-copy h3 {
  margin: 14px 0 14px;
  font: 400 clamp(26px, 2.6vw, 34px) / 1.18 Georgia, serif;
  letter-spacing: -0.03em;
}
.copy-description {
  color: var(--vp-c-text-2);
  font-size: 15px;
  line-height: 1.8;
}
.copy-points {
  list-style: none;
  margin: 20px 0 0;
  padding: 0;
  display: grid;
  gap: 9px;
  color: var(--vp-c-text-2);
  font-size: 13px;
  line-height: 1.6;
}
.copy-points li {
  position: relative;
  padding-left: 16px;
}
.copy-points li::before {
  content: "";
  position: absolute;
  left: 0;
  top: 9px;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--vp-c-brand-1);
  opacity: 0.75;
}
.copy-links {
  display: flex;
  flex-wrap: wrap;
  gap: 14px 24px;
  margin-top: 24px;
  font-size: 14px;
  font-weight: 600;
}
.copy-links a {
  color: var(--vp-c-brand-1);
}
.copy-links a.secondary-link {
  color: var(--vp-c-text-2);
  font-weight: 500;
}
.copy-links a.secondary-link:hover {
  color: var(--vp-c-brand-1);
}

.showcase-panel {
  min-width: 0;
  overflow: hidden;
  border: 1px solid var(--vp-c-divider);
  border-radius: 16px;
  background: var(--vp-c-bg-elv);
  box-shadow: 0 20px 60px #302b2908;
}
.panel-heading {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 16px 22px;
  border-bottom: 1px solid var(--vp-c-divider);
  font-size: 12px;
  color: var(--vp-c-text-2);
}
.panel-dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--vp-c-brand-1);
}
.panel-file {
  font-family: var(--vp-font-family-mono);
  font-size: 12px;
}
.panel-tag {
  margin-left: auto;
  color: var(--vp-c-text-3);
  font-size: 9px;
  letter-spacing: 0.08em;
}

.code-surface {
  margin: 0;
  padding: 24px 22px;
  overflow-x: auto;
  background: var(--vp-code-block-bg);
  font-family: var(--vp-font-family-mono);
  font-size: 13px;
  line-height: 1.75;
  color: var(--vp-c-text-1);
}
.tok-kw {
  color: var(--vp-c-brand-1);
}
.tok-type {
  color: #1d5b79;
}
.tok-fn {
  color: #6b3f8c;
}
.tok-str {
  color: #2f6f4e;
}
.tok-num {
  color: #9a5b13;
}
.tok-cm {
  color: var(--vp-c-text-3);
  font-style: italic;
}
:global(.dark) .tok-type {
  color: #8ecae6;
}
:global(.dark) .tok-fn {
  color: #d0b2f0;
}
:global(.dark) .tok-str {
  color: #92cdb1;
}
:global(.dark) .tok-num {
  color: #e9b872;
}

.tok-squiggle {
  text-decoration-line: underline;
  text-decoration-style: wavy;
  text-decoration-color: var(--vp-c-brand-1);
  text-underline-offset: 4px;
  background: var(--vp-c-brand-soft);
  border-radius: 3px;
  padding: 1px 2px;
}

.panel-footer {
  margin: 20px 22px 22px;
  padding: 18px 20px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
  background: var(--vp-c-bg-alt);
}
.footer-heading {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
  font-size: 10px;
  letter-spacing: 0.07em;
  color: var(--vp-c-text-3);
}
.status-good {
  color: #34745b;
  letter-spacing: 0;
  font-size: 11px;
  font-weight: 600;
}
:global(.dark) .status-good {
  color: #92cdb1;
}
.status-warn {
  color: var(--vp-c-brand-1);
  letter-spacing: 0;
  font-size: 11px;
  font-weight: 600;
}

.brand-compare {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 10px;
  margin-top: 14px;
  font-size: 12px;
  color: var(--vp-c-text-2);
}
.brand-compare > code {
  padding: 3px 8px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 5px;
  background: var(--vp-c-bg);
  color: var(--vp-c-text-1);
  font-size: 12px;
}
.brand-neq {
  color: var(--vp-c-brand-1);
  font-weight: 700;
}
.footer-note {
  margin-left: auto;
  font-size: 12px;
  color: var(--vp-c-text-2);
}

.diag-code {
  font-family: var(--vp-font-family-mono);
  font-size: 11px;
  letter-spacing: 0;
  color: var(--vp-c-text-1);
}
.diag-message {
  margin: 10px 0 14px;
  font-size: 13px;
  color: var(--vp-c-text-2);
}
.diag-message code {
  color: var(--vp-c-text-1);
}
.assist-chips {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: 12px;
}
.assist-chip {
  padding: 5px 10px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 5px;
  background: var(--vp-c-bg);
  color: var(--vp-c-text-2);
  font-size: 11px;
  line-height: 1.4;
}
.assist-chip code {
  font-size: 11px;
  color: var(--vp-c-text-1);
}

.mini-output {
  margin: 12px 0 10px;
  padding: 10px 12px;
  overflow-x: auto;
  border: 1px solid var(--vp-c-divider);
  border-radius: 6px;
  background: var(--vp-c-bg);
  font-family: var(--vp-font-family-mono);
  font-size: 12px;
  color: var(--vp-c-text-1);
}
.footer-caption {
  font-size: 12px;
  line-height: 1.6;
  color: var(--vp-c-text-2);
}
.footer-caption code {
  font-size: 11px;
  color: var(--vp-c-text-1);
}

@media (max-width: 959px) {
  .tab-bar {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
  .showcase-body {
    grid-template-columns: 1fr;
    gap: 32px;
  }
}
@media (max-width: 767px) {
  .feature-showcase {
    padding: 48px 0;
  }
  .footer-note {
    margin-left: 0;
    width: 100%;
  }
}
@media (max-width: 480px) {
  .tab-bar {
    grid-template-columns: 1fr;
  }
  .panel-tag {
    display: none;
  }
  .code-surface {
    padding: 18px 16px;
    font-size: 12px;
  }
  .panel-footer {
    margin: 16px;
    padding: 14px 16px;
  }
}
</style>
