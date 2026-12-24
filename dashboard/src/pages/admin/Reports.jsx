import { useState } from 'react'
import { CheckCircle2, DollarSign, Download, Receipt, XCircle } from 'lucide-react'
import { useApi } from '../../hooks/useApi'
import { download } from '../../api/client'
import { Card, EmptyState, ErrorState, PageHeader, PageLoader, StatCard, useToast } from '../../components/ui'
import { DonutChart, HBarChart, RevenueChart } from '../../components/charts'
import ReportFilters from '../../components/ReportFilters'
import { money } from '../../utils/format'

export default function Reports() {
  const [filters, setFilters] = useState({ period: 'daily', from: '', to: '' })
  const { data, loading, error, reload } = useApi('/admin/reports', filters)
  const toast = useToast()

  const exportCsv = async (type) => {
    try {
      await download('/admin/reports/export', { type, from: data?.range.from, to: data?.range.to }, `rupp-eat-${type}-${data?.range.from}-${data?.range.to}.csv`)
    } catch (e) { toast(e.message || 'Export failed', 'error') }
  }

  return (
    <>
      <PageHeader title="Reports & analytics" subtitle="Platform-wide sales, stores and products." />
      <ReportFilters value={filters} onChange={setFilters}>
        <div className="flex flex-wrap gap-2">
          {['orders', 'stores', 'products'].map((t) => (
            <button key={t} className="btn-outline btn-sm capitalize" onClick={() => exportCsv(t)} disabled={!data}><Download className="h-3.5 w-3.5" />{t} CSV</button>
          ))}
        </div>
      </ReportFilters>

      {error ? <ErrorState message={error} onRetry={reload} /> : loading || !data ? <PageLoader /> : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard label="Total sales" value={money(data.summary.revenue)} hint="Completed orders only" icon={DollarSign} tone="green" />
            <StatCard label="Completed orders" value={data.summary.completed_orders} hint={`of ${data.summary.total_orders} placed`} icon={CheckCircle2} />
            <StatCard label="Average order" value={money(data.summary.average_order_value)} icon={Receipt} tone="violet" />
            <StatCard label="Cancelled / rejected" value={data.summary.cancelled_orders} icon={XCircle} tone="red" />
          </div>

          <Card title={`Order & revenue trend (${data.range.from} → ${data.range.to})`} className="mt-6"><RevenueChart data={data.revenue} /></Card>

          <div className="mt-6 grid gap-6 lg:grid-cols-2">
            <Card title="Revenue by store (most popular stores)">
              {data.revenue_by_store.length ? <HBarChart data={data.revenue_by_store} dataKey="revenue" currency /> : <EmptyState title="No sales" />}
            </Card>
            <Card title="Most popular products">
              {data.best_sellers.length ? <HBarChart data={data.best_sellers.slice(0, 8)} dataKey="quantity" /> : <EmptyState title="No sales" />}
            </Card>
            <Card title="Order status"><DonutChart data={data.status_breakdown} /></Card>
          </div>

        </>
      )}
    </>
  )
}
