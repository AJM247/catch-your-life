import {supabase} from '../../../lib/supabase';
import {change} from '../actions';
import Link from 'next/link';
import {redirect} from 'next/navigation';
export default async function Page({searchParams}) {
 const p=await searchParams,s=await supabase();
 const {data:role}=await s.rpc('stage8_role');
 if(!['super','moderator'].includes(role))redirect('/admin');
 const filter=['all','pending','resolved'].includes(p.filter)?p.filter:'all';
 const q=typeof p.q==='string'?p.q.trim().slice(0,200):'';
 const page=Math.max(1,Math.min(100000,parseInt(p.page)||1));
 const {data,error}=await s.rpc('stage1217_reports',{q,filter,page_no:page});
 const total=data?.total||0,pages=Math.max(1,Math.ceil(total/20));
 const href=n=>'/admin/reports?'+new URLSearchParams({q,filter,page:String(n)});
 return <section className="verify15 reports17"><header><small>ADMINISTRATION / MODERATION</small><h1>Profile reports</h1><p>Review safety concerns and track report resolutions.</p></header>
 {p.ok&&<p role="status">Report marked resolved.</p>}{p.error&&<p role="alert">Action failed. Please try again.</p>}
 <form method="get" className="v15panel v15toolbar"><label className="reports17search">Search reports<input name="q" defaultValue={q} maxLength={200} placeholder="Report ID, member ID or reason"/></label><label>Status<select name="filter" defaultValue={filter}><option value="all">All reports</option><option value="pending">Pending</option><option value="resolved">Resolved</option></select></label><button>Filter</button><Link href="/admin/reports">Reset</Link></form>
 <div className="v15panel"><h2>Report queue</h2>{error?<p role="alert">Reports could not be loaded. Check permissions and the Stage 12.17 migration.</p>:<><p>{total} matching reports</p>{!data?.rows?.length?<div className="v15empty"><h3>No reports found</h3><p>No reports match the selected filters.</p><Link href="/admin/reports">View all reports</Link></div>:<div className="reports17list">{data.rows.map(r=><article key={r.id} className="reports17card"><div className="reports17head"><strong>Report #{r.id}</strong><span className={'v15status '+(r.resolved?'approved':'pending')}>{r.resolved?'Resolved':'Pending'}</span></div><p className="reports17reason">{r.reason}</p><dl><dt>Reported member</dt><dd>{r.reported||'Deleted member'}</dd><dt>Reporter</dt><dd>{r.reporter||'Deleted member'}</dd><dt>Submitted</dt><dd>{new Date(r.created_at).toLocaleString('en-GB',{timeZone:'UTC'})} UTC</dd></dl>{role==='super'&&!r.resolved&&<form action={change}><input type="hidden" name="op" value="resolve"/><input type="hidden" name="id" value={r.id}/><button>Mark resolved</button></form>}</article>)}</div>}</>}</div>
 {!error&&<nav className="v15toolbar" aria-label="Pagination"><span>Page {page} of {pages}</span>{page>1&&<Link href={href(page-1)}>Previous</Link>}{page<pages&&<Link href={href(page+1)}>Next</Link>}</nav>}</section>;
}
