// Fake /api/v1/admin/nda routes for the dashboard's mock mode, with the server's rules (AdminNdaController): one draft
// at a time, published versions frozen, the latest published version is the current one. Synthetic text and people.
import { ApiError } from '~/types/client'
import type { NdaAcceptanceRow, NdaApi, NdaDraftInput, NdaVersionRow } from '~/types/nda'

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T
const ADMIN = 'مدير المنصة (تجريبي)'
const BODY_V1 = 'نص تجريبي سابق لاتفاقية عدم الإفصاح.\n\n1. يلتزم الطبيب بسرية المعلومات التي يطّلع عليها في التطبيق.'
const BODY_V2 = [
  'نص تجريبي لاتفاقية عدم الإفصاح، يُستبدل بالنص المعتمد من العميل.',
  '1. يلتزم الطبيب بالمحافظة على سرية المعلومات التي يطّلع عليها من خلال التطبيق، وعدم الإفصاح عنها لأي طرف ثالث.',
  '2. تشمل المعلومات السرية الردود القانونية والتحليلات والمستندات وأي محتوى تقدّمه المنصة.',
  '3. يبقى هذا الالتزام قائمًا طوال مدة استخدام التطبيق وبعد انتهائها.',
].join('\n\n')

function seedVersions(): NdaVersionRow[] {
  const row = (version: number, body: string, publishedAt: string, sha: string): NdaVersionRow => ({
    id: `0194b000-0000-7000-8000-00000000000${version}`, version, title: 'اتفاقية عدم الإفصاح', bodyAr: body, bodyEn: null, contentSha256: sha.repeat(64),
    publishedAt, status: 'superseded', acceptancesCount: 0, createdByName: ADMIN, publishedByName: ADMIN, createdAt: publishedAt, updatedAt: publishedAt,
  })
  return [row(2, BODY_V2, '2026-12-15T08:00:00Z', 'b'), row(1, BODY_V1, '2026-11-02T08:00:00Z', 'a')]
}

const DENTISTS = ['د. سلمى التجريبية', 'د. خالد المثالي', 'د. ريم النموذجية', 'د. فهد الافتراضي', 'د. نورة التجريبية']

function seedAcceptances(versions: NdaVersionRow[]): NdaAcceptanceRow[] {
  const rows: NdaAcceptanceRow[] = []
  let id = 1
  for (const v of [...versions].reverse()) {
    DENTISTS.slice(0, v.version === 2 ? 3 : 5).forEach((name, i) => {
      const at = new Date(Date.parse(v.publishedAt!) + (i + 1) * 5 * 3_600_000).toISOString().replace('.000Z', 'Z')
      rows.push({
        id: id++, version: v.version, ndaVersionId: v.id, contentSha256: v.contentSha256!, acceptedAt: at, dentistId: `dentist-${i + 1}`, dentistName: name, signerName: name,
        ip: `10.0.0.${10 + i}`, userAgent: i % 2 ? 'Dart/3.10 (dart:io)' : 'DentLegal iOS', appVersion: '1.1.0 (2)', platform: i % 2 ? 'android' : 'ios',
      })
    })
  }
  return rows.reverse()
}

export function createNdaMocks(wait: (ms?: number) => Promise<void>): NdaApi {
  const versions = seedVersions()
  const acceptances = seedAcceptances(versions)
  let nextVersion = 3

  const refresh = () => {
    const current = versions.filter((v) => v.publishedAt).sort((a, b) => b.version - a.version)[0]
    for (const v of versions) {
      v.status = !v.publishedAt ? 'draft' : v.id === current?.id ? 'current' : 'superseded'
      v.acceptancesCount = acceptances.filter((a) => a.ndaVersionId === v.id).length
    }
  }
  const find = (id: string) => {
    const v = versions.find((x) => x.id === id)
    if (!v) throw new ApiError('not_found', 'العنصر غير موجود.')
    return v
  }
  const draftOnly = (v: NdaVersionRow) => {
    if (v.publishedAt) throw new ApiError('invalid_state', 'لا يمكن تعديل إصدار منشور. أنشئ مسودة جديدة.')
  }
  const apply = (v: NdaVersionRow, input: NdaDraftInput) => Object.assign(v, { title: input.title, bodyAr: input.bodyAr, bodyEn: input.bodyEn?.trim() ? input.bodyEn : null, updatedAt: new Date().toISOString() })

  return {
    async versions() {
      await wait()
      refresh()
      return { versions: clone([...versions].sort((a, b) => b.version - a.version)), dentistsCount: 12 }
    },
    async createDraft(input) {
      await wait()
      if (versions.some((v) => !v.publishedAt)) throw new ApiError('nda_draft_exists', 'توجد مسودة لم تُنشر بعد. عدّلها أو انشرها أولًا.')
      const now = new Date().toISOString()
      const v: NdaVersionRow = {
        id: `0194b000-0000-7000-8000-${String(nextVersion).padStart(12, '0')}`, version: nextVersion++, title: '', bodyAr: '', bodyEn: null, contentSha256: null, publishedAt: null,
        status: 'draft', acceptancesCount: 0, createdByName: ADMIN, publishedByName: null, createdAt: now, updatedAt: now,
      }
      versions.push(apply(v, input))
      return clone(v)
    },
    async updateDraft(id, input) {
      await wait()
      const v = find(id)
      draftOnly(v)
      return clone(apply(v, input))
    },
    async deleteDraft(id) {
      await wait()
      const v = find(id)
      draftOnly(v)
      versions.splice(versions.indexOf(v), 1)
    },
    async publish(id) {
      await wait()
      const v = find(id)
      if (v.publishedAt) throw new ApiError('invalid_state', 'هذا الإصدار منشور من قبل.')
      Object.assign(v, { publishedAt: new Date().toISOString(), publishedByName: ADMIN, contentSha256: [...`${v.version}${v.title}`].map((c) => c.charCodeAt(0).toString(16)).join('').padEnd(64, '0').slice(0, 64) })
      refresh()
      return clone(v)
    },
    async acceptances(filters = {}) {
      await wait()
      const q = filters.q?.trim()
      return clone(acceptances.filter((a) => (!filters.versionId || a.ndaVersionId === filters.versionId) && (!q || (a.dentistName ?? '').includes(q))))
    },
  }
}
