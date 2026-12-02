# CODY ZOMBIES — Script de Deploy Supabase (Banco + Edge Function Multiplayer/Dados)
# Execute no PowerShell dentro de Voxel_Zombie_Godot:
#   .\supabase\deploy_supabase.ps1
$ErrorActionPreference = "Stop"
Write-Host "1/4 Autenticando na Supabase CLI (entre na conta dona do projeto lamzmuqetigcjecikhpd)..." -ForegroundColor Cyan
npx supabase logout
npx supabase login
Write-Host "2/4 Vinculando projeto lamzmuqetigcjecikhpd..." -ForegroundColor Cyan
npx supabase link --project-ref lamzmuqetigcjecikhpd
Write-Host "3/4 Aplicando schema SQL (cz_users, cz_listings, cz_rooms, cz_leaderboard)..." -ForegroundColor Cyan
npx supabase db push
Write-Host "4/4 Fazendo deploy da Edge Function cody-api..." -ForegroundColor Cyan
npx supabase functions deploy cody-api --no-verify-jwt
Write-Host "CONCLUÍDO! Endpoint ativo em: https://lamzmuqetigcjecikhpd.supabase.co/functions/v1/cody-api" -ForegroundColor Green
