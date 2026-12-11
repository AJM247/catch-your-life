import {supabase} from './supabase';
import {redirect} from 'next/navigation';
export async function member(){const s=await supabase();const {data:{user}}=await s.auth.getUser();if(!user)redirect('/login');const {data:ok}=await s.rpc('stage4_adult');if(!ok)redirect('/onboarding');const {data:p,error}=await s.from('profiles').select('*').eq('id',user.id).single();if(error)throw new Error('Profile unavailable');return {s,user,p};}
export async function photos(s,id){let q=s.from('member_photos').select('*').order('slot');if(id)q=q.eq('user_id',id);const {data,error}=await q;if(error)throw new Error('Photos unavailable');return Promise.all(data.map(async p=>{const {data:d}=await s.storage.from('member-photos').createSignedUrl(p.path,60);return {...p,url:d?.signedUrl};}));}
