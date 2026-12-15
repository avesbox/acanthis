<script setup lang="ts">
import { computed, nextTick, ref } from 'vue'

export interface CompletionItem {
  label: string
  insert: string
  detail: string
  kind: 'fn' | 'method' | 'enum' | 'snippet'
}

const props = withDefaults(
  defineProps<{
    modelValue: string
    lang?: 'dart' | 'json'
    errorLine?: number | null
    placeholder?: string
    readonly?: boolean
    ariaLabel?: string
  }>(),
  {
    lang: 'dart',
    errorLine: null,
    placeholder: '',
    readonly: false,
    ariaLabel: 'Code editor',
  },
)

const emit = defineEmits<{
  (e: 'update:modelValue', value: string): void
}>()

const textareaRef = ref<HTMLTextAreaElement | null>(null)
const highlightRef = ref<HTMLPreElement | null>(null)
const gutterRef = ref<HTMLDivElement | null>(null)
const stageRef = ref<HTMLDivElement | null>(null)

// Autocomplete catalog for Acanthis Dart DSL
const FACTORIES: CompletionItem[] = [
  { label: 'string()', insert: 'string()$0', detail: 'String schema', kind: 'fn' },
  { label: 'integer()', insert: 'integer()$0', detail: 'Integer schema', kind: 'fn' },
  { label: 'number()', insert: 'number()$0', detail: 'Numeric (int/double) schema', kind: 'fn' },
  { label: 'boolean()', insert: 'boolean()$0', detail: 'Boolean schema', kind: 'fn' },
  { label: 'stringBool()', insert: 'stringBool()$0', detail: 'Accepts yes/no, 1/0, on/off, true/false', kind: 'fn' },
  { label: 'uri()', insert: 'uri()$0', detail: 'Parses string/Uri into Dart Uri', kind: 'fn' },
  { label: 'duration()', insert: 'duration()$0', detail: 'Parses Duration or ISO 8601 (PT30S)', kind: 'fn' },
  { label: 'date()', insert: 'date()$0', detail: 'DateTime schema', kind: 'fn' },
  { label: 'object({...})', insert: "object({\n  '$0': string(),\n})", detail: 'Fixed-shape object schema', kind: 'fn' },
  { label: 'list(...)', insert: 'list($0)', detail: 'Typed list schema', kind: 'fn' },
  { label: 'set(...)', insert: 'set($0)', detail: 'Unique set schema', kind: 'fn' },
  { label: 'record(...)', insert: 'record($0)', detail: 'Dynamic string-keyed map', kind: 'fn' },
  { label: 'union([...])', insert: 'union([$0])', detail: 'Matches first valid branch', kind: 'fn' },
  { label: 'discriminatedUnion(...)', insert: "discriminatedUnion('$0', {\n  'a': object({\n    'type': literal('a'),\n  }),\n})", detail: 'O(1) tag-indexed union', kind: 'fn' },
  { label: 'literal(...)', insert: "literal('$0')", detail: 'Exact literal value', kind: 'fn' },
  { label: 'template([...])', insert: "template(['$0', string()])", detail: 'Typed string template', kind: 'fn' },
  { label: 'nullable(...)', insert: 'nullable($0)', detail: 'Accepts null or inner schema', kind: 'fn' },
  { label: 'RegExp(...)', insert: "RegExp(r'^$0$')", detail: 'Regular expression pattern', kind: 'snippet' },
  { label: 'Duration(...)', insert: 'Duration(seconds: $0)', detail: 'Dart Duration literal', kind: 'snippet' },
]

const STRING_METHODS: CompletionItem[] = [
  { label: 'trim()', insert: 'trim()$0', detail: 'Strip leading/trailing whitespace', kind: 'method' },
  { label: 'email()', insert: 'email()$0', detail: 'Valid email address', kind: 'method' },
  { label: 'min(n)', insert: 'min($0)', detail: 'Minimum character length', kind: 'method' },
  { label: 'max(n)', insert: 'max($0)', detail: 'Maximum character length', kind: 'method' },
  { label: 'length(n)', insert: 'length($0)', detail: 'Exact character length', kind: 'method' },
  { label: 'notEmpty()', insert: 'notEmpty()$0', detail: 'Must not be empty', kind: 'method' },
  { label: 'contained([...])', insert: "contained(['$0'])", detail: 'Allowlist of string values', kind: 'method' },
  { label: 'url(...)', insert: "url(protocol: RegExp(r'^https$'))$0", detail: 'WHATWG URL (optional protocol/hostname)', kind: 'method' },
  { label: 'uuid(...)', insert: 'uuid(version: UuidVersion.v4)$0', detail: 'UUID (v1–v7)', kind: 'method' },
  { label: 'isoDate()', insert: 'isoDate()$0', detail: 'Strict ISO date (YYYY-MM-DD)', kind: 'method' },
  { label: 'isoDateTime(...)', insert: 'isoDateTime(offset: true)$0', detail: 'Strict ISO datetime (Z or offset)', kind: 'method' },
  { label: 'isoTime()', insert: 'isoTime()$0', detail: 'Strict ISO time (HH:MM:SS)', kind: 'method' },
  { label: 'iban()', insert: 'iban()$0', detail: 'Valid IBAN (MOD-97)', kind: 'method' },
  { label: 'card()', insert: 'card()$0', detail: 'Payment card (Luhn check)', kind: 'method' },
  { label: 'pattern(...)', insert: "pattern(RegExp(r'^$0$'))", detail: 'Match regular expression', kind: 'method' },
  { label: 'startsWith(...)', insert: "startsWith('$0')", detail: 'Must start with prefix', kind: 'method' },
  { label: 'endsWith(...)', insert: "endsWith('$0')", detail: 'Must end with suffix', kind: 'method' },
  { label: 'toLowerCase()', insert: 'toLowerCase()$0', detail: 'Transform to lowercase', kind: 'method' },
  { label: 'toUpperCase()', insert: 'toUpperCase()$0', detail: 'Transform to uppercase', kind: 'method' },
  { label: 'hexColor()', insert: 'hexColor()$0', detail: 'CSS hex color (#RRGGBB)', kind: 'method' },
  { label: 'jwt()', insert: 'jwt()$0', detail: 'JSON Web Token structure', kind: 'method' },
  { label: 'coerce()', insert: 'coerce()$0', detail: 'Coerce primitives to String', kind: 'method' },
  { label: 'warn(...)', insert: "warn(\n  onCheck: (v) => v.length >= $0,\n  name: 'app.warning',\n)", detail: 'Non-blocking warning predicate', kind: 'method' },
  { label: 'refine(...)', insert: "refine(\n  onCheck: (v) => v.length >= $0,\n  name: 'custom',\n  error: 'Custom message',\n)", detail: 'Custom validation predicate', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
  { label: 'withDefault(...)', insert: "withDefault('$0')", detail: 'Fallback when null', kind: 'method' },
]

const NUMBER_METHODS: CompletionItem[] = [
  { label: 'coerce()', insert: 'coerce()$0', detail: 'Parse numeric strings ("42" -> 42)', kind: 'method' },
  { label: 'gte(n)', insert: 'gte($0)', detail: 'Greater than or equal (>=)', kind: 'method' },
  { label: 'lte(n)', insert: 'lte($0)', detail: 'Less than or equal (<=)', kind: 'method' },
  { label: 'gt(n)', insert: 'gt($0)', detail: 'Strictly greater than (>)', kind: 'method' },
  { label: 'lt(n)', insert: 'lt($0)', detail: 'Strictly less than (<)', kind: 'method' },
  { label: 'between(a, b)', insert: 'between($0, 100)', detail: 'Inclusive range [a, b]', kind: 'method' },
  { label: 'positive()', insert: 'positive()$0', detail: 'Must be > 0', kind: 'method' },
  { label: 'nonNegative()', insert: 'nonNegative()$0', detail: 'Must be >= 0', kind: 'method' },
  { label: 'negative()', insert: 'negative()$0', detail: 'Must be < 0', kind: 'method' },
  { label: 'multipleOf(n)', insert: 'multipleOf($0)', detail: 'Divisible by n', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
  { label: 'withDefault(n)', insert: 'withDefault($0)', detail: 'Fallback when null', kind: 'method' },
]

const URI_METHODS: CompletionItem[] = [
  { label: 'https()', insert: 'https()$0', detail: 'Require https scheme', kind: 'method' },
  { label: 'http()', insert: 'http()$0', detail: 'Require http scheme', kind: 'method' },
  { label: 'host(...)', insert: "host('$0')", detail: 'Require specific host', kind: 'method' },
  { label: 'schemes([...])', insert: "schemes(['https'$0])", detail: 'Allowed URI schemes', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
]

const DURATION_METHODS: CompletionItem[] = [
  { label: 'coerce()', insert: 'coerce()$0', detail: 'Parse ISO 8601 strings ("PT30S")', kind: 'method' },
  { label: 'positive()', insert: 'positive()$0', detail: 'Must be > 0', kind: 'method' },
  { label: 'nonNegative()', insert: 'nonNegative()$0', detail: 'Must be >= 0', kind: 'method' },
  { label: 'min(...)', insert: 'min(Duration(seconds: $0))', detail: 'Minimum duration', kind: 'method' },
  { label: 'max(...)', insert: 'max(Duration(minutes: $0))', detail: 'Maximum duration', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
]

const BOOL_METHODS: CompletionItem[] = [
  { label: 'coerce()', insert: 'coerce()$0', detail: 'Coerce "true"/"false"/1/0', kind: 'method' },
  { label: 'isTrue()', insert: 'isTrue()$0', detail: 'Must be true', kind: 'method' },
  { label: 'isFalse()', insert: 'isFalse()$0', detail: 'Must be false', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
]

const COLLECTION_METHODS: CompletionItem[] = [
  { label: 'min(n)', insert: 'min($0)', detail: 'Minimum item count', kind: 'method' },
  { label: 'max(n)', insert: 'max($0)', detail: 'Maximum item count', kind: 'method' },
  { label: 'length(n)', insert: 'length($0)', detail: 'Exact item count', kind: 'method' },
  { label: 'notEmpty()', insert: 'notEmpty()$0', detail: 'At least 1 item', kind: 'method' },
  { label: 'unique()', insert: 'unique()$0', detail: 'No duplicate items', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
]

const OBJECT_METHODS: CompletionItem[] = [
  { label: 'optionals([...])', insert: "optionals(['$0'])", detail: 'Mark fields as optional', kind: 'method' },
  { label: 'unknownKeys(...)', insert: 'unknownKeys(AcanthisUnknownKeys.$0)', detail: 'strip, preserve, or reject extra keys', kind: 'method' },
  { label: 'namingConvention(...)', insert: 'namingConvention(AcanthisNamingConvention.$0)', detail: 'Accept snake_case / kebab-case wire keys', kind: 'method' },
  { label: 'atLeastOneOf([...])', insert: "atLeastOneOf(['$0', ''])", detail: 'Require at least one field present', kind: 'method' },
  { label: 'exactlyOneOf([...])', insert: "exactlyOneOf(['$0', ''])", detail: 'Require exactly one field present', kind: 'method' },
  { label: 'mutuallyExclusive([...])', insert: "mutuallyExclusive(['$0', ''])", detail: 'Forbid fields together', kind: 'method' },
  { label: 'requiredTogether([...])', insert: "requiredTogether(['$0', ''])", detail: 'All present or all absent', kind: 'method' },
  { label: 'partial()', insert: 'partial()$0', detail: 'Make every field optional', kind: 'method' },
  { label: 'nullable()', insert: 'nullable()$0', detail: 'Also accept null', kind: 'method' },
]

const ENUM_MEMBERS: Record<string, CompletionItem[]> = {
  AcanthisUnknownKeys: [
    { label: 'strip', insert: 'strip$0', detail: 'Drop undeclared keys (default)', kind: 'enum' },
    { label: 'preserve', insert: 'preserve$0', detail: 'Keep undeclared keys in output', kind: 'enum' },
    { label: 'reject', insert: 'reject$0', detail: 'Fail on any undeclared key', kind: 'enum' },
  ],
  AcanthisNamingConvention: [
    { label: 'snakeCase', insert: 'snakeCase$0', detail: 'Accept snake_case wire aliases', kind: 'enum' },
    { label: 'kebabCase', insert: 'kebabCase$0', detail: 'Accept kebab-case wire aliases', kind: 'enum' },
    { label: 'pascalCase', insert: 'pascalCase$0', detail: 'Accept PascalCase wire aliases', kind: 'enum' },
    { label: 'camelCase', insert: 'camelCase$0', detail: 'Accept camelCase wire aliases', kind: 'enum' },
  ],
  UuidVersion: [
    { label: 'v4', insert: 'v4$0', detail: 'Random UUID v4', kind: 'enum' },
    { label: 'v7', insert: 'v7$0', detail: 'Time-ordered UUID v7', kind: 'enum' },
    { label: 'v1', insert: 'v1$0', detail: 'Timestamp UUID v1', kind: 'enum' },
    { label: 'v3', insert: 'v3$0', detail: 'MD5 namespace UUID v3', kind: 'enum' },
    { label: 'v5', insert: 'v5$0', detail: 'SHA-1 namespace UUID v5', kind: 'enum' },
  ],
  AcanthisIssueSeverity: [
    { label: 'error', insert: 'error$0', detail: 'Blocks validation (default)', kind: 'enum' },
    { label: 'warning', insert: 'warning$0', detail: 'Non-blocking warning', kind: 'enum' },
    { label: 'info', insert: 'info$0', detail: 'Informational diagnostic', kind: 'enum' },
  ],
}

// Autocomplete state
const acOpen = ref(false)
const acItems = ref<CompletionItem[]>([])
const acIndex = ref(0)
const acReplaceStart = ref(0)
const acPos = ref({ top: 0, left: 0 })

function isInsideStringLiteral(before: string): boolean {
  let quote: string | null = null
  for (let i = 0; i < before.length; i++) {
    const ch = before[i]
    if (quote) {
      if (ch === '\\') {
        i++
      } else if (ch === quote) {
        quote = null
      }
    } else if (ch === "'" || ch === '"') {
      quote = ch
    } else if (ch === '/' && before[i + 1] === '/') {
      const nl = before.indexOf('\n', i)
      if (nl === -1) return true // inside line comment
      i = nl
    }
  }
  return quote !== null
}

function inferChainPool(beforeDot: string): CompletionItem[] {
  const enumMatch = beforeDot.match(/(\bAcanthisUnknownKeys|\bAcanthisNamingConvention|\bUuidVersion|\bAcanthisIssueSeverity)\s*$/)
  if (enumMatch) {
    return ENUM_MEMBERS[enumMatch[1]] ?? []
  }

  // Walk backwards to inspect the current expression segment
  const tail = beforeDot.slice(-260)
  if (/\}\s*\)\s*(?:\.[a-zA-Z_]\w*\([^)]*\)\s*)*$/.test(tail)) {
    return OBJECT_METHODS
  }

  // Isolate after the last field colon / assignment / comma at current expression start
  const lastSep = Math.max(
    tail.lastIndexOf(':'),
    tail.lastIndexOf('='),
    tail.lastIndexOf(','),
    tail.lastIndexOf('{'),
  )
  const expr = tail.slice(lastSep + 1).trimStart()
  if (/^string\s*\(/.test(expr)) return STRING_METHODS
  if (/^(?:integer|number|doubleType)\s*\(/.test(expr)) return NUMBER_METHODS
  if (/^uri\s*\(/.test(expr)) return URI_METHODS
  if (/^duration\s*\(/.test(expr)) return DURATION_METHODS
  if (/^boolean\s*\(/.test(expr)) return BOOL_METHODS
  if (/^(?:list|set)\s*\(/.test(expr)) return COLLECTION_METHODS
  if (/^object\s*\(/.test(expr)) return OBJECT_METHODS

  return [...STRING_METHODS.slice(0, 10), ...NUMBER_METHODS.slice(0, 4), ...OBJECT_METHODS.slice(0, 4)]
}

function computeCaretCoords(pos: number) {
  const ta = textareaRef.value
  const stage = stageRef.value
  if (!ta || !stage) return { top: 36, left: 16 }

  const before = props.modelValue.slice(0, pos)
  const linesArr = before.split('\n')
  const lineIdx = linesArr.length - 1
  const colIdx = linesArr[lineIdx].length

  const lineHeight = 13 * 1.62
  const charWidth = 7.82
  const rawTop = 14 + (lineIdx + 1) * lineHeight - ta.scrollTop + 2
  const rawLeft = 16 + colIdx * charWidth - ta.scrollLeft

  const maxLeft = Math.max(8, stage.clientWidth - 290)
  const maxTop = Math.max(8, stage.clientHeight - 230)

  const top = rawTop > maxTop && rawTop > 220 ? Math.max(8, rawTop - lineHeight - 210) : Math.max(8, Math.min(rawTop, maxTop))
  const left = Math.max(8, Math.min(rawLeft, maxLeft))
  return { top, left }
}

function updateAutocomplete(explicit = false) {
  if (props.lang !== 'dart' || props.readonly) {
    acOpen.value = false
    return
  }
  const ta = textareaRef.value
  if (!ta) return

  const pos = ta.selectionStart
  if (pos !== ta.selectionEnd) {
    acOpen.value = false
    return
  }

  const before = props.modelValue.slice(0, pos)
  if (isInsideStringLiteral(before)) {
    acOpen.value = false
    return
  }

  // Case 1: member completion after "."
  const dotMatch = before.match(/\.([a-zA-Z_]\w*)?$/)
  if (dotMatch) {
    const prefix = dotMatch[1] ?? ''
    const beforeDot = before.slice(0, before.length - dotMatch[0].length)
    const pool = inferChainPool(beforeDot)
    const filtered = pool.filter((item) =>
      item.label.toLowerCase().startsWith(prefix.toLowerCase()),
    )
    if (filtered.length > 0) {
      acItems.value = filtered
      acIndex.value = 0
      acReplaceStart.value = pos - prefix.length
      acPos.value = computeCaretCoords(pos)
      acOpen.value = true
      return
    }
    acOpen.value = false
    return
  }

  // Case 2: factory / keyword completion
  const wordMatch = before.match(/([a-zA-Z_]\w*)$/)
  const word = wordMatch ? wordMatch[1] : ''
  if (explicit || word.length >= 2) {
    const filtered = FACTORIES.filter((item) =>
      item.label.toLowerCase().startsWith(word.toLowerCase()),
    )
    if (filtered.length > 0 && !(filtered.length === 1 && filtered[0].label === `${word}()`)) {
      acItems.value = filtered
      acIndex.value = 0
      acReplaceStart.value = pos - word.length
      acPos.value = computeCaretCoords(pos)
      acOpen.value = true
      return
    }
  }

  acOpen.value = false
}

function applyCompletion(item: CompletionItem) {
  const ta = textareaRef.value
  if (!ta) return

  const pos = ta.selectionStart
  const value = props.modelValue

  // Preserve current line indent for multiline snippets
  const lineStart = value.lastIndexOf('\n', acReplaceStart.value - 1) + 1
  const baseIndent = (value.slice(lineStart, acReplaceStart.value).match(/^\s*/) ?? [''])[0]
  const rawInsert = item.insert.replace(/\n/g, `\n${baseIndent}`)
  const markerIdx = rawInsert.indexOf('$0')
  const cleanInsert = rawInsert.replace('$0', '')
  const caretOffset = markerIdx === -1 ? cleanInsert.length : markerIdx

  const next = value.slice(0, acReplaceStart.value) + cleanInsert + value.slice(pos)
  const nextCaret = acReplaceStart.value + caretOffset
  acOpen.value = false
  emit('update:modelValue', next)

  nextTick(() => {
    ta.focus()
    ta.selectionStart = ta.selectionEnd = nextCaret
    syncScroll()
    // If completion ended with ".", open next-level completions automatically (e.g. AcanthisUnknownKeys.)
    if (cleanInsert.slice(0, caretOffset).endsWith('.')) {
      updateAutocomplete(true)
    }
  })
}

function insertSnippet(snippet: string) {
  const ta = textareaRef.value
  const value = props.modelValue
  const start = ta ? ta.selectionStart : value.length
  const end = ta ? ta.selectionEnd : value.length
  const lineStart = value.lastIndexOf('\n', start - 1) + 1
  const baseIndent = (value.slice(lineStart, start).match(/^\s*/) ?? [''])[0]
  const formatted = snippet.replace(/\n/g, `\n${baseIndent}`)
  const markerIdx = formatted.indexOf('$0')
  const clean = formatted.replace('$0', '')
  const next = value.slice(0, start) + clean + value.slice(end)
  const nextCaret = start + (markerIdx === -1 ? clean.length : markerIdx)
  acOpen.value = false
  emit('update:modelValue', next)
  nextTick(() => {
    if (!ta) return
    ta.focus()
    ta.selectionStart = ta.selectionEnd = nextCaret
    syncScroll()
  })
}

function insertObjectField(fieldLine: string) {
  const ta = textareaRef.value
  const value = props.modelValue
  // Find the last closing "})" of an object({...}) block to insert right before it
  const idx = value.lastIndexOf('})')
  const markerIdx = fieldLine.indexOf('$0')
  const cleanLine = fieldLine.replace('$0', '')

  if (idx !== -1) {
    const before = value.slice(0, idx)
    const needsNewline = before.length > 0 && !before.endsWith('\n')
    const insertion = `${needsNewline ? '\n' : ''}  ${cleanLine}\n`
    const next = before + insertion + value.slice(idx)
    const caretBase = before.length + (needsNewline ? 1 : 0) + 2
    const nextCaret = caretBase + (markerIdx === -1 ? cleanLine.length : markerIdx)
    emit('update:modelValue', next)
    nextTick(() => {
      if (!ta) return
      ta.focus()
      ta.selectionStart = ta.selectionEnd = nextCaret
      syncScroll()
    })
    return
  }
  insertSnippet(fieldLine)
}

function focus() {
  textareaRef.value?.focus()
}

defineExpose({ insertSnippet, insertObjectField, focus })

// Syntax highlighting
function escapeHtml(input: string): string {
  return input
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
}

const DART_TOKEN_RE =
  /(\/\/[^\n]*|\/\*[\s\S]*?\*\/)|(\br?'(?:\\.|[^'\\])*'|\br?"(?:\\.|[^"\\])*")|\b(final|const|var|true|false|null)\b|\b(AcanthisUnknownKeys|AcanthisNamingConvention|AcanthisIssueSeverity|UuidVersion|AcanthisRegexes|RegExp|Duration|DateTime)\b|\b(object|record|list|set|tuple|tuple2|tuple3|union|discriminatedUnion|literal|template|nullable|string|number|integer|doubleType|boolean|stringBool|date|uri|duration|bigInt|bytes)\b(?=\s*\()|\b(\d+(?:\.\d+)?)\b|(\.[a-zA-Z_]\w*)(?=\s*\()|([a-zA-Z_]\w*)(?=\s*:)/g

const JSON_TOKEN_RE =
  /("(?:\\.|[^"\\])*")(\s*:)?|\b(true|false|null)\b|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)/g

function highlightDart(code: string): string {
  let out = ''
  let last = 0
  DART_TOKEN_RE.lastIndex = 0
  let m: RegExpExecArray | null
  while ((m = DART_TOKEN_RE.exec(code)) !== null) {
    if (m.index > last) out += escapeHtml(code.slice(last, m.index))
    const [full, comment, str, kw, typeName, factory, num, method, namedArg] = m
    if (comment) out += `<span class="ce-cm">${escapeHtml(comment)}</span>`
    else if (str) out += `<span class="ce-str">${escapeHtml(str)}</span>`
    else if (kw) out += `<span class="ce-kw">${escapeHtml(kw)}</span>`
    else if (typeName) out += `<span class="ce-ty">${escapeHtml(typeName)}</span>`
    else if (factory) out += `<span class="ce-fn">${escapeHtml(factory)}</span>`
    else if (num) out += `<span class="ce-num">${escapeHtml(num)}</span>`
    else if (method) out += `.<span class="ce-mth">${escapeHtml(method.slice(1))}</span>`
    else if (namedArg) out += `<span class="ce-arg">${escapeHtml(namedArg)}</span>`
    else out += escapeHtml(full)
    last = m.index + full.length
  }
  if (last < code.length) out += escapeHtml(code.slice(last))
  return out
}

function highlightJson(code: string): string {
  let out = ''
  let last = 0
  JSON_TOKEN_RE.lastIndex = 0
  let m: RegExpExecArray | null
  while ((m = JSON_TOKEN_RE.exec(code)) !== null) {
    if (m.index > last) out += escapeHtml(code.slice(last, m.index))
    const [full, str, colon, kw, num] = m
    if (str && colon) out += `<span class="ce-key">${escapeHtml(str)}</span>${escapeHtml(colon)}`
    else if (str) out += `<span class="ce-str">${escapeHtml(str)}</span>`
    else if (kw) out += `<span class="ce-kw">${escapeHtml(kw)}</span>`
    else if (num) out += `<span class="ce-num">${escapeHtml(num)}</span>`
    else out += escapeHtml(full)
    last = m.index + full.length
  }
  if (last < code.length) out += escapeHtml(code.slice(last))
  return out
}

const lines = computed(() => {
  const count = props.modelValue.split('\n').length
  return Array.from({ length: Math.max(count, 1) }, (_, idx) => idx + 1)
})

const highlightedHtml = computed(() => {
  const raw = props.modelValue
  const body = props.lang === 'json' ? highlightJson(raw) : highlightDart(raw)
  return `${body}\n`
})

function syncScroll() {
  const ta = textareaRef.value
  if (!ta) return
  if (highlightRef.value) {
    highlightRef.value.scrollTop = ta.scrollTop
    highlightRef.value.scrollLeft = ta.scrollLeft
  }
  if (gutterRef.value) {
    gutterRef.value.scrollTop = ta.scrollTop
  }
}

function onInput(event: Event) {
  const target = event.target as HTMLTextAreaElement
  emit('update:modelValue', target.value)
  nextTick(() => updateAutocomplete(false))
}

function onBlur() {
  // Small delay so clicking an autocomplete item completes before closing
  setTimeout(() => {
    acOpen.value = false
  }, 140)
}

function onKeydown(event: KeyboardEvent) {
  if (props.readonly) return
  const ta = textareaRef.value
  if (!ta) return

  // Ctrl+Space opens autocomplete
  if (event.ctrlKey && event.code === 'Space' && props.lang === 'dart') {
    event.preventDefault()
    updateAutocomplete(true)
    return
  }

  // Handle autocomplete navigation
  if (acOpen.value && acItems.value.length > 0) {
    if (event.key === 'ArrowDown') {
      event.preventDefault()
      acIndex.value = (acIndex.value + 1) % acItems.value.length
      return
    }
    if (event.key === 'ArrowUp') {
      event.preventDefault()
      acIndex.value = (acIndex.value - 1 + acItems.value.length) % acItems.value.length
      return
    }
    if (event.key === 'Enter' || event.key === 'Tab') {
      event.preventDefault()
      applyCompletion(acItems.value[acIndex.value])
      return
    }
    if (event.key === 'Escape') {
      event.preventDefault()
      acOpen.value = false
      return
    }
  }

  if (event.key === 'Tab') {
    event.preventDefault()
    const start = ta.selectionStart
    const end = ta.selectionEnd
    const value = props.modelValue

    if (event.shiftKey) {
      const lineStart = value.lastIndexOf('\n', start - 1) + 1
      if (value.slice(lineStart, lineStart + 2) === '  ') {
        const next = value.slice(0, lineStart) + value.slice(lineStart + 2)
        emit('update:modelValue', next)
        requestAnimationFrame(() => {
          ta.selectionStart = Math.max(lineStart, start - 2)
          ta.selectionEnd = Math.max(lineStart, end - 2)
        })
      }
      return
    }

    const next = `${value.slice(0, start)}  ${value.slice(end)}`
    emit('update:modelValue', next)
    requestAnimationFrame(() => {
      ta.selectionStart = ta.selectionEnd = start + 2
    })
    return
  }

  if (event.key === 'Enter') {
    const start = ta.selectionStart
    const end = ta.selectionEnd
    const value = props.modelValue
    const lineStart = value.lastIndexOf('\n', start - 1) + 1
    const currentLine = value.slice(lineStart, start)
    const indentMatch = currentLine.match(/^\s*/)
    const baseIndent = indentMatch ? indentMatch[0] : ''
    const trimmed = currentLine.trimEnd()
    const extra =
      trimmed.endsWith('{') || trimmed.endsWith('[') || trimmed.endsWith('(')
        ? '  '
        : ''
    event.preventDefault()
    const insertion = `\n${baseIndent}${extra}`
    const next = `${value.slice(0, start)}${insertion}${value.slice(end)}`
    emit('update:modelValue', next)
    requestAnimationFrame(() => {
      ta.selectionStart = ta.selectionEnd = start + insertion.length
      syncScroll()
    })
  }
}
</script>

<template>
  <div class="ce-root">
    <div ref="gutterRef" class="ce-gutter" aria-hidden="true">
      <div
        v-for="n in lines"
        :key="n"
        class="ce-ln"
        :class="{ 'ce-ln--err': errorLine === n }"
      >
        {{ n }}
      </div>
    </div>
    <div ref="stageRef" class="ce-stage">
      <pre
        ref="highlightRef"
        class="ce-highlight"
        aria-hidden="true"
      ><code v-html="highlightedHtml"></code></pre>
      <textarea
        ref="textareaRef"
        class="ce-textarea"
        :value="modelValue"
        :placeholder="placeholder"
        :readonly="readonly"
        :aria-label="ariaLabel"
        spellcheck="false"
        autocomplete="off"
        autocorrect="off"
        autocapitalize="off"
        @input="onInput"
        @scroll="syncScroll"
        @keydown="onKeydown"
        @blur="onBlur"
        @click="acOpen = false"
      />

      <!-- Inline IDE autocomplete menu -->
      <div
        v-if="acOpen && acItems.length > 0"
        class="ce-ac"
        :style="{ top: `${acPos.top}px`, left: `${acPos.left}px` }"
        role="listbox"
        aria-label="Acanthis autocomplete suggestions"
      >
        <button
          v-for="(item, idx) in acItems.slice(0, 9)"
          :key="item.label"
          type="button"
          class="ce-ac-item"
          :class="{ 'is-active': idx === acIndex }"
          @mousedown.prevent="applyCompletion(item)"
          @mouseenter="acIndex = idx"
        >
          <span class="ce-ac-kind" :class="`k-${item.kind}`">
            {{ item.kind === 'fn' ? 'ƒ' : item.kind === 'enum' ? 'E' : '·' }}
          </span>
          <span class="ce-ac-label">{{ item.label }}</span>
          <span class="ce-ac-detail">{{ item.detail }}</span>
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.ce-root {
  position: relative;
  display: flex;
  flex: 1 1 auto;
  min-height: 0;
  width: 100%;
  background: var(--ce-bg, #faf9f6);
  font-family: var(--vp-font-family-mono);
  font-size: 13px;
  line-height: 1.62;
  tab-size: 2;
  overflow: hidden;
}

.dark .ce-root {
  background: var(--ce-bg-dark, #131210);
}

.ce-gutter {
  flex: 0 0 auto;
  width: 42px;
  padding: 14px 10px 14px 0;
  text-align: right;
  color: rgba(24, 21, 18, 0.32);
  background: rgba(24, 21, 18, 0.02);
  border-right: 1px solid rgba(24, 21, 18, 0.06);
  user-select: none;
  overflow: hidden;
  font-variant-numeric: tabular-nums;
}

.dark .ce-gutter {
  color: rgba(243, 240, 234, 0.28);
  background: rgba(255, 255, 255, 0.015);
  border-right-color: rgba(255, 255, 255, 0.06);
}

.ce-ln {
  height: 1.62em;
  line-height: 1.62;
}

.ce-ln--err {
  color: #dc2626;
  font-weight: 700;
  background: rgba(220, 38, 38, 0.1);
}

.ce-stage {
  position: relative;
  flex: 1 1 auto;
  min-width: 0;
  min-height: 0;
  overflow: hidden;
}

.ce-highlight,
.ce-textarea {
  position: absolute;
  inset: 0;
  margin: 0;
  padding: 14px 16px;
  width: 100%;
  height: 100%;
  border: 0;
  outline: none;
  font: inherit;
  line-height: inherit;
  letter-spacing: 0;
  white-space: pre;
  word-wrap: normal;
  overflow: auto;
  box-sizing: border-box;
  tab-size: 2;
}

.ce-highlight {
  pointer-events: none;
  color: #1f1c18;
  background: transparent;
}

.dark .ce-highlight {
  color: #ece8e1;
}

.ce-highlight code {
  font: inherit;
  background: transparent;
  padding: 0;
}

.ce-textarea {
  resize: none;
  color: transparent;
  background: transparent;
  caret-color: #c2410c;
  -webkit-text-fill-color: transparent;
}

.dark .ce-textarea {
  caret-color: #fb923c;
}

.ce-textarea::selection {
  background: rgba(194, 65, 12, 0.18);
  -webkit-text-fill-color: transparent;
}

.dark .ce-textarea::selection {
  background: rgba(251, 146, 60, 0.24);
}

/* Autocomplete popover */
.ce-ac {
  position: absolute;
  z-index: 30;
  width: 300px;
  max-height: 224px;
  overflow-y: auto;
  padding: 4px;
  border-radius: 8px;
  border: 1px solid rgba(24, 21, 18, 0.14);
  background: #ffffff;
  box-shadow: 0 10px 28px rgba(24, 21, 18, 0.12);
  font-family: var(--vp-font-family-base);
}

.dark .ce-ac {
  background: #1c1a17;
  border-color: rgba(243, 240, 234, 0.14);
  box-shadow: 0 12px 30px rgba(0, 0, 0, 0.45);
}

.ce-ac-item {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 5px 8px;
  border: 0;
  border-radius: 5px;
  background: transparent;
  color: #1c1916;
  text-align: left;
  cursor: pointer;
  font-size: 12px;
}

.dark .ce-ac-item {
  color: #efeae2;
}

.ce-ac-item.is-active {
  background: rgba(194, 65, 12, 0.1);
}

.dark .ce-ac-item.is-active {
  background: rgba(251, 146, 60, 0.16);
}

.ce-ac-kind {
  flex: 0 0 auto;
  width: 16px;
  height: 16px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  border-radius: 4px;
  font-family: var(--vp-font-family-mono);
  font-size: 10.5px;
  font-weight: 700;
}

.ce-ac-kind.k-fn {
  color: #9a3412;
  background: rgba(194, 65, 12, 0.12);
}

.ce-ac-kind.k-method {
  color: #0f766e;
  background: rgba(15, 118, 110, 0.12);
}

.ce-ac-kind.k-enum {
  color: #6d28d9;
  background: rgba(109, 40, 217, 0.12);
}

.ce-ac-kind.k-snippet {
  color: #b45309;
  background: rgba(180, 83, 9, 0.12);
}

.ce-ac-label {
  flex: 0 0 auto;
  font-family: var(--vp-font-family-mono);
  font-weight: 600;
  font-size: 12px;
}

.ce-ac-detail {
  flex: 1 1 auto;
  min-width: 0;
  color: #78716c;
  font-size: 11px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  text-align: right;
}

.dark .ce-ac-detail {
  color: #a8a29e;
}

/* Syntax tokens — warm editorial palette */
:deep(.ce-cm) { color: #8c8277; font-style: italic; }
:deep(.ce-kw) { color: #b45309; font-weight: 600; }
:deep(.ce-fn) { color: #9a3412; font-weight: 600; }
:deep(.ce-mth) { color: #0f766e; }
:deep(.ce-ty) { color: #6d28d9; }
:deep(.ce-str) { color: #15803d; }
:deep(.ce-key) { color: #9a3412; }
:deep(.ce-num) { color: #1d4ed8; }
:deep(.ce-arg) { color: #7c2d12; }

.dark :deep(.ce-cm) { color: #7c746a; }
.dark :deep(.ce-kw) { color: #f59e0b; }
.dark :deep(.ce-fn) { color: #fb923c; }
.dark :deep(.ce-mth) { color: #5eead4; }
.dark :deep(.ce-ty) { color: #c4b5fd; }
.dark :deep(.ce-str) { color: #86efac; }
.dark :deep(.ce-key) { color: #fdba74; }
.dark :deep(.ce-num) { color: #93c5fd; }
.dark :deep(.ce-arg) { color: #fed7aa; }
</style>
