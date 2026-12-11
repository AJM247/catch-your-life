import {supabase} from '../../../lib/supabase';
import Link from 'next/link';
const stamp=v=>{const d=new Date(v);return v&&!Number.isNaN(d.getTime())?d.toISOString().replace('T',' ').slice(0,19):'—'};
export default async function Page({searchParams}){
 const p=await searchParams,n=Number(p.page),page=Number.isSafeInteger(n)&&n>0?Math.min(n,1000000):1,s=await supabase();
 const {data,error}=await s.rpc('stage8_data',{section:'logs',page_no:page});
 if(error||!data)return <p role="alert">Unable to load activity logs. Super Administrator access is required.</p>;
 const rows=data.rows||[],total=Number(data.total)||0,pages=Math.max(1,Math.ceil(total/20));
 return <section className="logs24"><header className="logs24-head"><small>ADMINISTRATION / SYSTEM &amp; ACCESS</small><h1>Activity logs</h1><p>Review recorded administrative actions and audit history.</p></header>
 <div className="logs24-stats"><div><small>Total recorded actions</small><strong>{total.toLocaleString()}</strong></div><div><small>Actions on this page</small><strong>{rows.length}</strong></div></div>
 <section className="logs24-panel"><div className="logs24-toolbar"><div><h2>Audit history</h2><p>Newest records first · All timestamps in UTC</p></div><Link href={'/admin/logs?page='+page}>Refresh</Link></div>
 {rows.length?<div className="admin8table"><table><thead><tr><th>ID</th><th>Time (UTC)</th><th>Actor</th><th>Action</th><th>Target</th></tr></thead><tbody>{rows.map(r=><tr key={r.id}><td>#{r.id}</td><td>{stamp(r.created_at)}</td><td className="logs24-id">{r.actor||'Not recorded'}</td><td><span className="logs24-action">{r.action}</span></td><td className="logs24-id">{r.target||'—'}</td></tr>)}</tbody></table></div>:<div className="logs24-empty"><h3>No activity records on this page</h3><p>{total?'Return to the first page to view records.':'Recorded administrative actions will appear here.'}</p></div>}
 <nav className="logs24-nav" aria-label="Activity log pagination">{page>1&&<Link href="/admin/logs?page=1">First</Link>}{page>1&&<Link href={'/admin/logs?page='+ (page-1)}>Previous</Link>}<span>Page {page} of {pages}</span>{page<pages&&<Link href={'/admin/logs?page='+ (page+1)}>Next</Link>}</nav></section><p className="logs24-note">Audit history is read-only here and includes only actions recorded by the existing audit system.</p></section>;
}
