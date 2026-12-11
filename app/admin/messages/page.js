import {supabase} from '../../../lib/supabase';
import Link from 'next/link';
import {redirect} from 'next/navigation';
export default async function Page({searchParams}) {
 const p=await searchParams,s=await supabase();
 const {data:role}=await s.rpc('stage8_role');
 if(!['super','moderator'].includes(role))redirect('/admin');
 const q=typeof p.q==='string'?p.q.trim().slice(0,200):'';
 const page=Math.max(1,Math.min(100000,parseInt(p.page)||1));
 const {data,error}=await s.rpc('stage1218_messages',{q,page_no:page});
 const total=data?.total??0,pages=Math.max(1,Math.ceil(total/20));
 const href=n=>'/admin/messages?'+new URLSearchParams({q,page:String(n)});
 return <section className="verify15 reports17"><header><small>ADMINISTRATION / CONNECTIONS</small><h1>Messaging administration</h1><p>Review reported message evidence. Private conversations are not available here.</p></header>
 {error?<div className="v15panel" role="alert">Messaging reports could not be loaded. Check permissions and the Stage 12.18 migration.</div>:<><div className="msg18stats"><div className="v15panel"><small>Total messages</small><h2>{data.messages}</h2></div><div className="v15panel"><small>Reported messages</small><h2>{data.reports}</h2></div></div>
 <form method="get" className="v15panel v15toolbar"><label className="reports17search">Search reports<input name="q" defaultValue={q} maxLength={200} placeholder="Report ID, reporter ID, message ID or reason"/></label><button>Search</button><Link href="/admin/messages">Reset</Link></form>
 <div className="v15panel"><h2>Reported messages</h2><p>{total} matching reports</p>{!data.rows?.length?<div className="v15empty"><h3>No reports found</h3><p>No message reports match your search.</p><Link href="/admin/messages">View all reports</Link></div>:<div className="reports17list">{data.rows.map(r=><article key={r.id} className="reports17card"><div className="reports17head"><strong>Message report</strong><span className="v15status pending">Reported</span></div><p className="reports17reason">{r.reason}</p><dl><dt>Report ID</dt><dd>{r.id}</dd><dt>Reporter</dt><dd>{r.reporter}</dd><dt>Message ID</dt><dd>{r.message_id||'Deleted message'}</dd><dt>Submitted</dt><dd>{r.created_at?new Date(r.created_at).toLocaleString('en-GB',{timeZone:'UTC'})+' UTC':'Unknown'}</dd></dl><details><summary>Review reported evidence</summary><blockquote className="msg18evidence">{r.evidence}</blockquote></details></article>)}</div>}</div>
 <nav className="v15toolbar" aria-label="Pagination"><span>Page {page} of {pages}</span>{page>1&&<Link href={href(page-1)}>Previous</Link>}{page<pages&&<Link href={href(page+1)}>Next</Link>}</nav></> }</section>;
}
