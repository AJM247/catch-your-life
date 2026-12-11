'use client';
import {useState} from 'react';
import {useFormStatus} from 'react-dom';
import {checkout} from './actions';
function Submit(){const {pending}=useFormStatus();return <button type="submit" disabled={pending}>{pending?'Please wait…':'Continue to payment'}</button>}
export default function PaymentForm({id,cardEnabled,instructions}){const [method,setMethod]=useState(cardEnabled?'stripe':'manual');return <form action={checkout} className="price-payment"><input type="hidden" name="plan" value={id}/><label>Coupon code (optional)<input name="coupon" maxLength={50} placeholder="Enter code"/></label><label>Payment method<select name="method" value={method} onChange={e=>setMethod(e.target.value)}>{cardEnabled&&<option value="stripe">Card (Stripe)</option>}<option value="manual">Manual transfer</option></select></label>{method==='manual'&&<><p className="price-note">{instructions}</p><label>Transfer reference<input name="reference" required minLength={3} maxLength={200} placeholder="Transaction reference"/></label></>}<Submit/></form>}
