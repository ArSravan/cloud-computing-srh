# Session 4: the generator on GKE

## kubectl get pods -o wide
```
NAME                        READY   STATUS    RESTARTS   AGE   IP           NODE                             NOMINATED NODE   READINESS GATES
generator-fc6659df7-fnc96   1/1     Running   0          14m   10.68.0.19   gke-freight-main-79a7446f-7pht   <none>           <none>
```

## kubectl rollout history deployment/generator
```
deployment.apps/generator 
REVISION  CHANGE-CAUSE
2         <none>
3         <none>

```

## What happened when I deleted the pod

A new pod with a different name was running within about four seconds. I never told Kubernetes to restart anything: the Deployment declares that one copy should exist, and when there were none, its controller created a new pod to bring the actual state back to the desired state.
