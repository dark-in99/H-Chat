require('dotenv').config();
const express = require('express');
const http = require('http');
const cors = require('cors');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const { Server } = require('socket.io');

if (!process.env.DATABASE_URL || !process.env.JWT_SECRET) {
  console.error('Set DATABASE_URL and JWT_SECRET in backend/.env'); process.exit(1);
}
const pool = new Pool({ connectionString: process.env.DATABASE_URL, ssl: process.env.DATABASE_SSL === 'true' ? { rejectUnauthorized:false } : undefined });
const app = express(), server = http.createServer(app);
const io = new Server(server, { cors: { origin: '*' } });
app.use(cors()); app.use(express.json({ limit:'32kb' }));
const sign = user => jwt.sign({ id:String(user.id) }, process.env.JWT_SECRET, { expiresIn:'30d' });
async function auth(req,res,next) {
  try {
    const token=(req.headers.authorization||'').replace(/^Bearer\s+/i,'');
    const payload=jwt.verify(token,process.env.JWT_SECRET);
    const result=await pool.query('SELECT id,name,email FROM users WHERE id=$1',[payload.id]);
    if(!result.rowCount) return res.status(401).json({error:'حساب غير موجود'});
    req.user=result.rows[0]; next();
  } catch { res.status(401).json({error:'جلسة غير صالحة'}); }
}
app.get('/health',(_,res)=>res.json({ok:true,service:'H-Chat API'}));
app.post('/auth/register',async(req,res)=>{
  try {
    const name=String(req.body.name||'').trim(), email=String(req.body.email||'').trim().toLowerCase(), password=String(req.body.password||'');
    if(name.length<2 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || password.length<8)
      return res.status(400).json({error:'أدخل اسماً وبريداً صحيحاً وكلمة مرور من 8 أحرف على الأقل'});
    const hash=await bcrypt.hash(password,12);
    const q=await pool.query('INSERT INTO users(name,email,password_hash) VALUES($1,$2,$3) RETURNING id,name,email',[name,email,hash]);
    res.status(201).json({token:sign(q.rows[0]),user:q.rows[0]});
  } catch(e){res.status(e.code==='23505'?409:500).json({error:e.code==='23505'?'البريد مستخدم مسبقاً':'حدث خطأ في الخادم'});}
});
app.post('/auth/login',async(req,res)=>{
  try {
    const email=String(req.body.email||'').trim().toLowerCase(), password=String(req.body.password||'');
    const q=await pool.query('SELECT id,name,email,password_hash FROM users WHERE email=$1',[email]);
    if(!q.rowCount || !(await bcrypt.compare(password,q.rows[0].password_hash))) return res.status(401).json({error:'بيانات الدخول غير صحيحة'});
    const {password_hash,...user}=q.rows[0]; res.json({token:sign(user),user});
  }catch{res.status(500).json({error:'حدث خطأ في الخادم'});}
});
app.get('/me',auth,(req,res)=>res.json({user:req.user}));
app.get('/users',auth,async(req,res)=>{
  const q=await pool.query('SELECT id,name FROM users WHERE id<>$1 ORDER BY name',[req.user.id]); res.json({users:q.rows});
});
app.get('/messages/:peerId',auth,async(req,res)=>{
  const peer=req.params.peerId;
  const q=await pool.query(`SELECT id,sender_id,receiver_id,text,created_at FROM messages
    WHERE (sender_id=$1 AND receiver_id=$2) OR (sender_id=$2 AND receiver_id=$1)
    ORDER BY created_at ASC LIMIT 500`,[req.user.id,peer]);
  res.json({messages:q.rows});
});
app.post('/messages',auth,async(req,res)=>{
  try {
    const to=String(req.body.to||''), text=String(req.body.text||'').trim();
    if(!/^\d+$/.test(to)||text.length<1||text.length>4000) return res.status(400).json({error:'رسالة أو مستلم غير صالح'});
    const exists=await pool.query('SELECT id FROM users WHERE id=$1',[to]);
    if(!exists.rowCount) return res.status(404).json({error:'المستخدم غير موجود'});
    const q=await pool.query('INSERT INTO messages(sender_id,receiver_id,text) VALUES($1,$2,$3) RETURNING id,sender_id,receiver_id,text,created_at',[req.user.id,to,text]);
    const message=q.rows[0]; io.to(`user:${to}`).emit('message',message); res.status(201).json({message});
  }catch{res.status(500).json({error:'تعذر حفظ الرسالة'});}
});
io.use((socket,next)=>{
  try { const payload=jwt.verify(socket.handshake.auth?.token,process.env.JWT_SECRET); socket.userId=String(payload.id); next(); }
  catch { next(new Error('Unauthorized')); }
});
io.on('connection',socket=>{
  socket.join(`user:${socket.userId}`);
  socket.on('join',()=>socket.join(`user:${socket.userId}`));
});
const port=Number(process.env.PORT||3000);
server.listen(port,()=>console.log(`H-Chat API listening on ${port}`));
