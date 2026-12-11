'use server';
import {supabase} from '../lib/supabase';
import {redirect} from 'next/navigation';
export async function register(form){const dob=String(form.get('dob'));const birth=new Date(dob+'T00:00:00Z');const cutoff=new Date();cutoff.setUTCFullYear(cutoff.getUTCFullYear()-18);if(!Number.isFinite(+birth)||birth>cutoff||form.get('adult')!=='on')redirect('/register?error=You+must+be+18+or+older');const s=await supabase();const {error}=await s.auth.signUp({email:String(form.get('email')),password:String(form.get('password')),options:{data:{birth_date:dob,display_name:String(form.get('name')).trim()}}});if(error)redirect('/register?error=Registration+failed');redirect('/login?notice=Check+your+email+to+confirm+your+account')}
export async function login(form){const s=await supabase();const {error}=await s.auth.signInWithPassword({email:String(form.get('email')),password:String(form.get('password'))});if(error)redirect('/login?error=Invalid+credentials+or+unconfirmed+email');redirect('/dashboard')}
export async function logout(){const s=await supabase();await s.auth.signOut();redirect('/')}
