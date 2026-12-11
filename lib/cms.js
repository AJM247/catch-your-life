import {supabase} from './supabase';
export const site=()=>{try{return new URL(process.env.NEXT_PUBLIC_SITE_URL).origin}catch{return null}};
export async function cms(){return supabase()}
export function media(s,path){return path&&/^[a-zA-Z0-9._/-]+$/.test(path)?s.storage.from('cms-media').getPublicUrl(path).data.publicUrl:null}
export async function entry(kind,slug){const s=await cms();const {data}=await s.from('stage11_content').select('*').eq('kind',kind).eq('slug',slug).eq('status','published').lte('publish_at',new Date().toISOString()).maybeSingle();return {s,data}}
export async function entryMeta(kind,slug){const {s,data:d}=await entry(kind,slug);if(!d)return {robots:{index:false,follow:false}};const url=site()?site()+'/'+(kind==='post'?'blog':'pages')+'/'+d.slug:undefined;return {title:d.seo_title||d.title,description:d.description,alternates:url?{canonical:url}:undefined,robots:{index:true,follow:true},openGraph:{title:d.seo_title||d.title,description:d.description,url,images:media(s,d.image)?[media(s,d.image)]:[],type:kind==='post'?'article':'website'}}}
