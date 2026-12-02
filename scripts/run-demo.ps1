# Ejecuta el laboratorio completo y genera las capturas en evidencias\
# Requiere: kubectl, docker (imagenes rollouts-demo:v1/v2/v3), python+playwright y kubectl-argo-rollouts.exe
param([string]$Plugin = "$PSScriptRoot\..\..\bin\kubectl-argo-rollouts.exe")
$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$E = "$root\evidencias"; $K = $Plugin; $ns = 'rollouts-demo'
New-Item -ItemType Directory -Force $E | Out-Null

function Cap($n, $title, [scriptblock]$sb, $cmdline) {
  $o = (& $sb 2>&1 | Out-String) -replace "`e\[[0-9;]*m", ''
  "PS C:\rollouts-lab> $cmdline`n`n$o" | Set-Content "$E\$n.txt" -Encoding utf8
  python "$PSScriptRoot\render_term.py" "$E\$n.txt" "$E\$n.png" $title
}
function Traffic($svc) {
  kubectl exec -n $ns tester -- sh -c "for i in `$(seq 1 50); do wget -qO- http://$svc | grep -o '<title>App v[0-9]' | cut -c8-; done | sort | uniq -c"
}
$trafficCmd = 'kubectl exec tester -- (50 peticiones HTTP al Service)'
$get = 'kubectl argo rollouts get rollout'

kubectl delete ns $ns --ignore-not-found --wait=true | Out-Null
kubectl apply -f "$root\k8s\canary\rollout-canary.yaml" | Out-Null
kubectl run tester -n $ns --image=rollouts-demo:v1 --image-pull-policy=Never --restart=Never --command -- sleep 7200 | Out-Null
kubectl wait -n $ns --for=condition=Ready pod/tester --timeout=90s | Out-Null
Start-Sleep 20

# ---------- CANARY ----------
Cap 01-canary-v1-estable "Estado inicial - Rollout app-canary (v1)" { & $K get rollout app-canary -n $ns --no-color } "$get app-canary -n rollouts-demo"
Cap 02-canary-trafico-v1 "Trafico inicial" { Traffic app-canary } $trafficCmd
& $K set image app-canary web=rollouts-demo:v2 -n $ns | Out-Null; Start-Sleep 12
Cap 03-canary-v2-20pct "Canary v2 al 20% - pausa manual" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts set image app-canary web=rollouts-demo:v2 -n rollouts-demo`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"
Cap 04-canary-trafico-20pct "Trafico con 20% hacia v2" { Traffic app-canary } $trafficCmd
& $K promote app-canary -n $ns | Out-Null; Start-Sleep 12
Cap 05-canary-v2-40pct "Promocion manual -> 40% (pausa 120s)" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts promote app-canary -n rollouts-demo`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"
Cap 06-canary-trafico-40pct "Trafico con 40% hacia v2" { Traffic app-canary } $trafficCmd
& $K promote app-canary -n $ns | Out-Null; Start-Sleep 10
Cap 07-canary-v2-60pct "Promocion manual -> 60% (pausa 120s)" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts promote app-canary -n rollouts-demo`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"
& $K promote app-canary -n $ns --full | Out-Null; Start-Sleep 20
Cap 08-canary-v2-100pct "Promocion completa -> v2 estable" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts promote app-canary -n rollouts-demo --full`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"
Cap 09-canary-trafico-100pct "Trafico 100% v2" { Traffic app-canary } $trafficCmd

# ---------- FALLA Y ROLLBACK ----------
& $K set image app-canary web=rollouts-demo:v3 -n $ns | Out-Null; Start-Sleep 25
Cap 10-falla-v3-detectada "v3 defectuosa: el canary no pasa a Ready" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts set image app-canary web=rollouts-demo:v3 -n rollouts-demo`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"
Cap 11-falla-v3-usuarios-protegidos "Los usuarios siguen recibiendo solo v2" { Traffic app-canary } $trafficCmd
& $K abort app-canary -n $ns | Out-Null; Start-Sleep 10
Cap 12-rollback-abort "Rollback 1: abort (todo el trafico a v2 estable)" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts abort app-canary -n rollouts-demo`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"
& $K undo app-canary -n $ns | Out-Null; Start-Sleep 8
& $K promote app-canary -n $ns --full | Out-Null; Start-Sleep 20
Cap 13-rollback-undo "Rollback 2: undo (la spec vuelve a v2)" { & $K get rollout app-canary -n $ns --no-color } "kubectl argo rollouts undo app-canary -n rollouts-demo`nPS C:\rollouts-lab> $get app-canary -n rollouts-demo"

# ---------- BLUE-GREEN ----------
kubectl apply -f "$root\k8s\bluegreen\rollout-bluegreen.yaml" | Out-Null; Start-Sleep 20
Cap 14-bg-v1-activo "Blue-Green: v1 activo" { & $K get rollout app-bluegreen -n $ns --no-color } "$get app-bluegreen -n rollouts-demo"
& $K set image app-bluegreen web=rollouts-demo:v2 -n $ns | Out-Null; Start-Sleep 20
Cap 15-bg-preview-v2 "Blue-Green: v2 en preview, v1 sigue activo" { & $K get rollout app-bluegreen -n $ns --no-color } "kubectl argo rollouts set image app-bluegreen web=rollouts-demo:v2 -n rollouts-demo`nPS C:\rollouts-lab> $get app-bluegreen -n rollouts-demo"
Cap 16-bg-trafico-previo "Active=v1 / Preview=v2" { "--- app-bg-active ---"; Traffic app-bg-active; "--- app-bg-preview ---"; Traffic app-bg-preview } "kubectl exec tester -- (peticiones a app-bg-active y app-bg-preview)"
& $K promote app-bluegreen -n $ns | Out-Null; Start-Sleep 12
Cap 17-bg-promovido "Blue-Green: promocion manual, v2 activo" { & $K get rollout app-bluegreen -n $ns --no-color; "--- app-bg-active ---"; Traffic app-bg-active } "kubectl argo rollouts promote app-bluegreen -n rollouts-demo`nPS C:\rollouts-lab> $get app-bluegreen -n rollouts-demo"
& $K undo app-bluegreen -n $ns | Out-Null; Start-Sleep 6
& $K promote app-bluegreen -n $ns | Out-Null; Start-Sleep 12
Cap 18-bg-rollback "Blue-Green: rollback (undo + promote) -> v1 activo" { & $K get rollout app-bluegreen -n $ns --no-color; "--- app-bg-active ---"; Traffic app-bg-active } "kubectl argo rollouts undo app-bluegreen -n rollouts-demo`nPS C:\rollouts-lab> kubectl argo rollouts promote app-bluegreen -n rollouts-demo"
Write-Host "Listo."
