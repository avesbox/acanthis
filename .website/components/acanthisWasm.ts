export type AcanthisLocale = 'en' | 'it'

export interface EmailPreviewResult {
  isValid: boolean
  revision: number
  value: string | null
  pointer: string
  code: string | null
  message: string | null
  transport: { version: number; issues: unknown[] }
}

export interface DynamicFieldSpec {
  id?: string
  name: string
  type: string
  optional?: boolean
  nullable?: boolean
  coerce?: boolean
  trim?: boolean
  min?: number | string | null
  max?: number | string | null
  warnMin?: number | null
  enumValues?: string[]
  httpsOnly?: boolean
  isoOffset?: boolean
  positiveOnly?: boolean
}

export interface DynamicSchemaSpec {
  unknownKeys: 'strip' | 'preserve' | 'reject'
  namingConvention: 'none' | 'snakeCase' | 'kebabCase' | 'pascalCase'
  siblingRule?: {
    kind: 'none' | 'atLeastOneOf' | 'exactlyOneOf' | 'mutuallyExclusive' | 'requiredTogether'
    fields: string[]
  }
  fields: DynamicFieldSpec[]
}

export interface PlaygroundIssue {
  pointer: string
  field: string
  code: string
  severity: 'error' | 'warning' | 'info'
  message: string
}

export interface FormFieldInfo {
  name: string
  kind: 'string' | 'number' | 'integer' | 'boolean' | 'enum' | 'json'
  optional: boolean
  nullable: boolean
  choices?: string[]
  isDiscriminator?: boolean
  hint?: string
}

export interface PlaygroundResult {
  ok: boolean
  parseError?: string
  schemaError?: string
  line?: number
  column?: number
  isValid?: boolean
  hasWarnings?: boolean
  elapsedUs?: number
  value?: unknown
  issues?: PlaygroundIssue[]
  transport?: { version: number; issues: unknown[] }
  jsonSchema?: string | null
  exportNotice?: string | null
  formFields?: FormFieldInfo[]
}

export interface DslMockResult {
  ok: boolean
  json?: string
  error?: string
}

export interface AcanthisWasmApi {
  validateEmail(email: string, locale: AcanthisLocale): EmailPreviewResult
  evalDynamic(
    spec: DynamicSchemaSpec,
    inputJson: string,
    locale: AcanthisLocale,
  ): PlaygroundResult
  mockDynamic(spec: DynamicSchemaSpec, seed: number): string
  evalDsl(dartCode: string, inputJson: string, locale: AcanthisLocale): PlaygroundResult
  mockDsl(dartCode: string, seed: number): DslMockResult
}

declare global {
  interface Window {
    __acanthisWasmValidateEmail?: (email: string, locale: string) => string
    __acanthisWasmEvalDynamic?: (specJson: string, inputJson: string, locale: string) => string
    __acanthisWasmMockDynamic?: (specJson: string, seed: number) => string
    __acanthisWasmEvalDsl?: (dartCode: string, inputJson: string, locale: string) => string
    __acanthisWasmMockDsl?: (dartCode: string, seed: number) => string
  }
}

let cachedPromise: Promise<AcanthisWasmApi> | null = null

export function loadAcanthisWasm(): Promise<AcanthisWasmApi> {
  if (typeof window === 'undefined') {
    return Promise.reject(new Error('Wasm is only available in the browser.'))
  }
  if (cachedPromise) return cachedPromise

  cachedPromise = (async () => {
    const loaderUrl = '/wasm/acanthis_demo.mjs'
    const wasmUrl = '/wasm/acanthis_demo.wasm'

    const loaderResponse = await fetch(loaderUrl)
    if (!loaderResponse.ok) {
      throw new Error(`Failed to fetch ${loaderUrl} (${loaderResponse.status})`)
    }
    const loaderBlobUrl = URL.createObjectURL(
      new Blob([await loaderResponse.text()], { type: 'text/javascript' }),
    )

    let mod
    try {
      mod = await import(/* @vite-ignore */ loaderBlobUrl)
    } finally {
      URL.revokeObjectURL(loaderBlobUrl)
    }

    let compiled
    try {
      compiled = await mod.compileStreaming(fetch(wasmUrl))
    } catch {
      const response = await fetch(wasmUrl)
      if (!response.ok) {
        throw new Error(`Failed to fetch ${wasmUrl} (${response.status})`)
      }
      compiled = await mod.compile(await response.arrayBuffer())
    }

    const instance = await compiled.instantiate()
    instance.invokeMain()

    if (
      !window.__acanthisWasmValidateEmail ||
      !window.__acanthisWasmEvalDynamic ||
      !window.__acanthisWasmEvalDsl
    ) {
      throw new Error('Acanthis Wasm module did not register bridge functions.')
    }

    return {
      validateEmail(email: string, locale: AcanthisLocale): EmailPreviewResult {
        return JSON.parse(window.__acanthisWasmValidateEmail!(email, locale))
      },
      evalDynamic(
        spec: DynamicSchemaSpec,
        inputJson: string,
        locale: AcanthisLocale,
      ): PlaygroundResult {
        return JSON.parse(
          window.__acanthisWasmEvalDynamic!(JSON.stringify(spec), inputJson, locale),
        )
      },
      mockDynamic(spec: DynamicSchemaSpec, seed: number): string {
        return window.__acanthisWasmMockDynamic!(JSON.stringify(spec), seed)
      },
      evalDsl(
        dartCode: string,
        inputJson: string,
        locale: AcanthisLocale,
      ): PlaygroundResult {
        return JSON.parse(window.__acanthisWasmEvalDsl!(dartCode, inputJson, locale))
      },
      mockDsl(dartCode: string, seed: number): DslMockResult {
        return JSON.parse(window.__acanthisWasmMockDsl!(dartCode, seed))
      },
    }
  })().catch((err) => {
    cachedPromise = null
    throw err
  })

  return cachedPromise
}
