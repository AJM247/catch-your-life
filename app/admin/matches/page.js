import Link from 'next/link';
import {redirect} from 'next/navigation';
import {supabase} from '../../../lib/supabase';
export default async function Page(){
 const s=await supabase();
 const {data:role}=await s.rpc('stage8_role');
 if(!['super','moderator'].includes(role))redirect('/admin');
 const {data,error}=await s.rpc('stage6_admin');
 const cards=[['matches','Mutual matches','♡','Current mutual connections'],['recent_matches','New matches · 7 days','↗','Connections created in the last seven days'],['likes','Likes','♥','Current standard likes'],['super_likes','Super Likes','★','Current premium reactions'],['passes','Passes','→','Current pass reactions'],['notifications','Match notifications','◇','Stored matchmaking notifications']];
 const reactions=Number(data?.likes||0)+Number(data?.super_likes||0)+Number(data?.passes||0);
 return <section className="verify15 match19"><header><small>ADMINISTRATION / CONNECTIONS</small><h1>Matchmaking overview</h1><p>Monitor community connections and reaction activity without exposing private member relationships.</p></header>
 <nav className="v15toolbar"><Link href="/admin">Dashboard</Link><Link href="/admin/matches">Refresh statistics</Link><Link href="/admin/messages">Message reports</Link></nav>
 {error||!data?<div className="v15panel" role="alert"><h2>Statistics unavailable</h2><p>Check administrator permissions and the Stage 12.19 migration.</p></div>:<><div className="match19grid">{cards.map(([key,label,icon,desc])=><article className="v15panel" key={key}><div className="match19head"><span>{label}</span><span aria-hidden="true" className="match19icon">{icon}</span></div><strong className="match19number">{data[key]==null?'—':Number(data[key]).toLocaleString('en-US')}</strong><p>{desc}</p></article>)}</div><div className="v15panel"><h2>Reaction breakdown</h2><p>{reactions.toLocaleString('en-US')} current reactions</p>{reactions===0?<div className="v15empty">No reaction activity yet.</div>:cards.filter(([key])=>['likes','super_likes','passes'].includes(key)).map(([key,label])=><div className="match19bar" key={key}><div><span>{label}</span><strong>{Number(data[key]||0).toLocaleString('en-US')}</strong></div><progress max={reactions} value={Number(data[key]||0)} aria-label={label}/></div>)}<small>These are current stored reactions, not lifetime event counts. Removed reactions and matches are not included.</small></div></>}
 </section>;
}
