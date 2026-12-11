import {supabase} from '../../lib/supabase';
export default async function Page(){const s=await supabase();const {data,error}=await s.rpc('stage8_data',{section:'dashboard'});if(error)return <p>Access denied.</p>;return <><h1>Dashboard</h1><div className="admin8stats">{Object.entries(data).map(([k,v])=><article key={k}><small>{k.replaceAll('_',' ')}</small><h2>{v}</h2></article>)}</div></>}
