import { useState } from 'react'
import { Building2, Pencil, Plus, Trash2 } from 'lucide-react'
import { useApi } from '../../hooks/useApi'
import { del, post, put } from '../../api/client'
import { Badge, ConfirmDialog, ErrorState, Field, Modal, PageHeader, PageLoader, Spinner, Toggle, useToast } from '../../components/ui'
import { firstError } from '../../utils/format'

const PATH = { faculty: 'faculties', building: 'buildings' }

/** Faculties → buildings. Used by the campus map and to say where each store is. */
export default function Campus() {
  const { data, loading, error, reload } = useApi('/admin/campus')
  const [form, setForm] = useState(null) // { type, parent, item }
  const [deleting, setDeleting] = useState(null)
  const toast = useToast()

  if (error) return <ErrorState message={error} onRetry={reload} />
  if (loading || !data) return <PageLoader />

  const remove = async () => {
    try {
      await del(`/admin/${PATH[deleting.type]}/${deleting.item.id}`)
      toast('Deleted')
      setDeleting(null)
      reload(true)
    } catch (e) { toast(firstError(e), 'error') }
  }

  const actions = (type, item) => (
    <span className="flex gap-1">
      <button className="btn-ghost p-1.5" title="Edit" onClick={() => setForm({ type, item })}><Pencil className="h-3.5 w-3.5" /></button>
      <button className="btn-ghost p-1.5 text-red-600" title="Delete" onClick={() => setDeleting({ type, item })}><Trash2 className="h-3.5 w-3.5" /></button>
    </span>
  )

  const buildingBlock = (b) => (
    <div key={b.id} className="flex items-center gap-2 rounded-xl border border-line px-3 py-2.5">
      <Building2 className="h-4 w-4 text-brand-600" />
      <span className="flex-1 text-sm font-semibold">{b.name} <span className="text-muted">({b.code})</span></span>
      {!b.is_active && <Badge tone="red">Inactive</Badge>}
      {actions('building', b)}
    </div>
  )

  return (
    <>
      <PageHeader title="Campus locations" subtitle="RUPP faculties and buildings, shown on the campus map and used for store locations." actions={<>
        <button className="btn-outline" onClick={() => setForm({ type: 'building' })}><Plus className="h-4 w-4" />Building</button>
        <button className="btn-accent" onClick={() => setForm({ type: 'faculty' })}><Plus className="h-4 w-4" />Faculty</button>
      </>} />
      <div className="space-y-4">
        {data.faculties.map((f) => (
          <div key={f.id} className="card p-4">
            <div className="mb-3 flex items-center gap-2">
              <h3 className="flex-1 font-bold">{f.name} <span className="text-sm font-medium text-muted">· {f.code}</span></h3>
              {!f.is_active && <Badge tone="red">Inactive</Badge>}
              <button className="btn-ghost btn-sm" onClick={() => setForm({ type: 'building', parent: f })}><Plus className="h-3.5 w-3.5" />Building</button>
              {actions('faculty', f)}
            </div>
            <div className="space-y-2">{f.buildings.map(buildingBlock)}{!f.buildings.length && <p className="text-sm text-muted">No buildings.</p>}</div>
          </div>
        ))}
        {data.unassigned_buildings.length > 0 && (
          <div className="card p-4"><h3 className="mb-3 font-bold">Other buildings</h3><div className="space-y-2">{data.unassigned_buildings.map(buildingBlock)}</div></div>
        )}
      </div>
      {form && <CampusForm {...form} faculties={data.faculties} onClose={() => setForm(null)} onSaved={() => { setForm(null); reload(true) }} />}
      <ConfirmDialog open={!!deleting} title={`Delete ${deleting?.item.name}?`} message="It will no longer appear on the campus map." confirmLabel="Delete" danger onClose={() => setDeleting(null)} onConfirm={remove} />
    </>
  )
}

function CampusForm({ type, item, parent, faculties, onClose, onSaved }) {
  const isNew = !item
  const toast = useToast()
  const [form, setForm] = useState(() => ({
    faculty: { name: item?.name || '', code: item?.code || '', description: item?.description || '', is_active: item?.is_active ?? true },
    building: { name: item?.name || '', code: item?.code || '', faculty_id: item?.faculty_id || parent?.id || '', is_active: item?.is_active ?? true },
  })[type])
  const [errors, setErrors] = useState({})
  const [saving, setSaving] = useState(false)
  const set = (k) => (e) => setForm({ ...form, [k]: e.target.value })
  const err = (k) => errors[k]?.[0]

  const save = async () => {
    setSaving(true)
    try {
      const body = { ...form }
      if (type === 'building') body.faculty_id = body.faculty_id || null
      if (isNew) await post(`/admin/${PATH[type]}`, body)
      else await put(`/admin/${PATH[type]}/${item.id}`, body)
      toast('Saved')
      onSaved()
    } catch (e) {
      setErrors(e.errors || {})
      toast(firstError(e), 'error')
    } finally { setSaving(false) }
  }

  return (
    <Modal open onClose={onClose} size="sm" title={`${isNew ? 'Add' : 'Edit'} ${type}`}
      footer={<><button className="btn-outline" onClick={onClose}>Cancel</button><button className="btn-primary" disabled={saving} onClick={save}>{saving && <Spinner className="h-4 w-4 text-white" />}Save</button></>}>
      <div className="space-y-4">
        <Field label="Name" error={err('name')}><input className="input" value={form.name} onChange={set('name')} /></Field>
        <Field label="Code" error={err('code')}><input className="input" value={form.code} onChange={set('code')} placeholder={type === 'faculty' ? 'FE' : 'ENG'} /></Field>
        {type === 'building' && (
          <Field label="Faculty" error={err('faculty_id')}>
            <select className="input" value={form.faculty_id} onChange={set('faculty_id')}>
              <option value="">None (shared building)</option>
              {faculties.map((f) => <option key={f.id} value={f.id}>{f.name}</option>)}
            </select>
          </Field>
        )}
        <div className="flex items-center gap-3"><Toggle checked={form.is_active} onChange={(v) => setForm({ ...form, is_active: v })} label="Active" /><span className="text-sm">Active</span></div>
      </div>
    </Modal>
  )
}
