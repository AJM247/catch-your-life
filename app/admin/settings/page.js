import {supabase} from '../../../lib/supabase';
import {change,brand} from '../actions';
export default async function Page({searchParams}){
 const p=await searchParams,s=await supabase();
 const {data,error}=await s.rpc('stage8_data',{section:'settings'});
 if(error||!data)return <p role="alert">Unable to load website settings. Super Administrator access is required.</p>;
 return <section className="settings23">
 <header className="settings23-head"><small>ADMINISTRATION / SYSTEM &amp; ACCESS</small><h1>Website settings</h1><p>Manage your website identity and branding.</p></header>
 {p.error&&<p className="settings23-error" role="alert">{p.error}</p>}{p.ok&&<p className="settings23-success" role="status">Settings saved successfully.</p>}
 <section className="settings23-panel"><h2>General settings</h2><p>Update the name and tagline used by the website.</p><form action={change}><input type="hidden" name="op" value="settings"/><label>Site name<input name="site_name" defaultValue={data.site_name} maxLength={80} required/></label><label>Tagline<input name="tagline" defaultValue={data.tagline} maxLength={200}/></label><div><button>Save general settings</button></div></form></section>
 <h2>Website branding</h2><div className="settings23-grid">{['logo','favicon'].map(v=><section className="settings23-panel" key={v}><h3>{v==='logo'?'Website logo':'Website favicon'}</h3><p>{v==='logo'?'Your website brand image.':'The icon used in browser tabs.'}</p><div className={'settings23-preview '+v}>{data[v]?<img src={s.storage.from('site-branding').getPublicUrl(data[v]).data.publicUrl} alt={'Current '+v}/>:<span>No custom {v} uploaded</span>}</div><form action={brand}><input type="hidden" name="value" value={v}/><label>Choose {v} image<input type="file" name="file" accept="image/png,image/jpeg,image/webp" required/></label><small>PNG, JPEG or WebP. Maximum 2 MB. {v==='favicon'?'A square image is recommended.':'A transparent PNG is recommended.'}</small><button>Upload {v}</button></form></section>)}</div>
 <p className="settings23-note">Branding images are publicly visible. Upload only images you have permission to use.</p></section>;
}
