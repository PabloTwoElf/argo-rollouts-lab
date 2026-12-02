# Despliegue progresivo con Argo Rollouts (Canary y Blue-Green)

Tarea individual: liberar nuevas versiones de una aplicacion en Kubernetes sin afectar abruptamente a los usuarios.

## Estructura
- `app/v1`, `app/v2`, `app/v3`: imagenes diferenciadas (nginx). v3 simula una version defectuosa (responde HTTP 500).
- `k8s/canary/rollout-canary.yaml`: Rollout con estrategia Canary (20% -> 40% -> 60% -> 80% -> 100%), pausas manuales y temporizadas.
- `k8s/bluegreen/rollout-bluegreen.yaml`: Rollout con estrategia Blue-Green y promocion manual.
- `scripts/run-demo.ps1`: ejecuta todo el flujo y genera las capturas en `evidencias/`.
- `evidencias/`: capturas (PNG) y su salida de texto.

## Reproducir
```powershell
# 1. Instalar Argo Rollouts
kubectl create namespace argo-rollouts
kubectl apply --server-side --force-conflicts -n argo-rollouts -f https://github.com/argoproj/argo-rollouts/releases/latest/download/install.yaml
# 2. Construir imagenes
docker build -t rollouts-demo:v1 app/v1 ; docker build -t rollouts-demo:v2 app/v2 ; docker build -t rollouts-demo:v3 app/v3
# 3. Canary
kubectl apply -f k8s/canary/rollout-canary.yaml
kubectl argo rollouts set image app-canary web=rollouts-demo:v2 -n rollouts-demo
kubectl argo rollouts promote app-canary -n rollouts-demo      # promocion manual
kubectl argo rollouts abort app-canary -n rollouts-demo        # rollback 1
kubectl argo rollouts undo app-canary -n rollouts-demo         # rollback 2
# 4. Blue-Green
kubectl apply -f k8s/bluegreen/rollout-bluegreen.yaml
```
