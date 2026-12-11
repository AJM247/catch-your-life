import {member} from '../../../lib/member';
import {redirect} from 'next/navigation';
import Link from 'next/link';
import {moderate} from '../../profile/actions';
export default async function Page({searchParams}) {
 const {s}=await member();
 const {data:role}=await s.rpc('stage8_role');
 if(!['super','moderator'].includes(role))redirect('/admin');
 const q=await searchParams;
 const filter=['pending','approved','rejected','all'].includes(q.filter)?q.filter:'pending';
 const page=Math.max(1,Math.min(100000,parseInt(q.page)||1));
 let query=s.from('member_photos').select('user_id,slot,path,status,created_at',{count:'exact'});
 if(filter!=='all')query=query.eq('status',filter);
 const {data,error,count}=await query.order('created_at',{ascending:false}).order('user_id').order('slot').range((page-1)*20,page*20-1);
 const rows=await Promise.all((data||[]).map(async p=>({...p,url:(await s.storage.from('member-photos').createSignedUrl(p.path,60)).data?.signedUrl})));
 const pages=Math.max(1,Math.ceil((count||0)/20));
 return <section className="verify15 photo16"><header><h1>Photo moderation</h1><p>Review member photos before they appear in discovery.</p></header>
 {q.error&&<p role="alert">Photo update failed. Please try again.</p>}{q.saved&&<p role="status">Photo status updated.</p>}
 <form method="get" className="v15panel v15toolbar"><label>Photo status<select name="filter" defaultValue={filter}>{['pending','approved','rejected','all'].map(x=><option key={x} value={x}>{x[0].toUpperCase()+x.slice(1)}</option>)}</select></label><button>Filter</button><Link href="/admin/photos">Reset</Link>{!error&&<span>{count||0} matching photos</span>}</form>
 <div className="v15panel"><h2>Member photos</h2>{error?<p role="alert">Photos could not be loaded. Check your permissions and try again.</p>:!rows.length?<div className="v15empty"><h3>No photos found</h3><p>No photos match this filter.</p><Link href="?filter=all">View all photos</Link></div>:<div className="photo16grid">{rows.map(p=><article key={p.path} className="photo16card">{p.url?<a href={p.url} target="_blank" rel="noreferrer"><img src={p.url} alt="Member photo for moderation" loading="lazy"/></a>:<div className="photo16missing">Preview unavailable</div>}<div className="photo16body"><span className={'v15status '+p.status}>{p.status}</span><small>Member: {p.user_id}</small><small>Photo slot {p.slot} · {new Date(p.created_at).toLocaleDateString('en-GB')}</small><form action={moderate}><input type="hidden" name="user" value={p.user_id}/><input type="hidden" name="slot" value={p.slot}/><input type="hidden" name="filter" value={filter}/><input type="hidden" name="page" value={page}/><button name="status" value="approved" disabled={!p.url||p.status==='approved'}>Approve</button><button className="v15reject" name="status" value="rejected" disabled={p.status==='rejected'}>Reject</button></form></div></article>)}</div>}</div>
 <nav className="v15toolbar" aria-label="Pagination"><span>Page {page} of {pages}</span>{page>1&&<Link href={'?filter='+filter+'&page='+(page-1)}>Previous</Link>}{page<pages&&<Link href={'?filter='+filter+'&page='+(page+1)}>Next</Link>}</nav></section>;
}
