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

## Rolling update and rollback

I changed the generator Deployment configuration to MODE=air and RATE="5" and applied it using kubectl apply -f k8s/generator.yaml.

The rolling update completed successfully. The generator logs showed only AIR events.

I checked the Deployment history and then rolled back using:

```
kubectl rollout undo deployment/generator
```

After the rollback, the logs showed both OCEAN and AIR events again, confirming that the previous configuration (MODE=both) was restored.

Finally, I restored the YAML file to MODE=both and RATE="1" and applied it again so the configuration file matches the intended final state.

We chose GKE Standard because it provides greater control over node pools, machine types, and cluster configuration. This flexibility allows us to optimize infrastructure costs and resources as the application grows. GKE Autopilot is an alternative that reduces operational overhead by automatically managing the underlying infrastructure.
