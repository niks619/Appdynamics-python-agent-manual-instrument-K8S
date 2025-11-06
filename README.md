# Manual Instrumentation of AppDynamics Python Agent on Kubernetes

This repository demonstrates the manual instrumentation of a **Python application** with **AppDynamics** running on **Kubernetes** using an **init container** and **proxy container** approach.

---

## 📘 Prerequisites

Before starting, ensure you have the following:
- Access to a **Kubernetes cluster**
- **Docker** installed and configured
- **AppDynamics SaaS/Controller** credentials
- **kubectl** and **docker** CLIs configured properly
- Basic understanding of Kubernetes deployments

---

## 🧩 Step 1: Create the AppDynamics Secret

Create a Kubernetes **Secret** to securely store your AppDynamics credentials.

**File:** `appd-agent-secret.yaml`

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: appd-agent-secret
type: Opaque
data:
  username: YWNjQGVuaGFuY2Vkc29mdHdhcmVzb2x1dGlvbnMtbmZy
  password: MTIz
  access-key: cnJzbWRoeWNsMTA4
```

> ⚠️ The values above are **base64 encoded**. Update them with your own AppDynamics credentials.

Apply the secret:
```bash
kubectl apply -f appd-agent-secret.yaml
```

---

## ⚙️ Step 2: Create the AppDynamics ConfigMap

The ConfigMap stores your AppDynamics controller configuration.  
Replace placeholders like `controller-details` with your actual controller host and account name.

**File:** `appd-python-config.yaml`

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: appd-python-config
data:
  APPDYNAMICS_AGENT_APPLICATION_NAME: "Python-App"
  APPDYNAMICS_AGENT_TIER_NAME: "Backend"
  APPDYNAMICS_AGENT_REUSE_NODE_NAME_PREFIX: "$(HOSTNAME)"
  APPDYNAMICS_AGENT_REUSE_NODE_NAME: "true"
  APPDYNAMICS_AGENT_ACCOUNT_NAME: "controller-details"
  APPDYNAMICS_CONTROLLER_HOST_NAME: "controller-details.saas.appdynamics.com"
  APPDYNAMICS_CONTROLLER_PORT: "443"
  APPDYNAMICS_CONTROLLER_SSL_ENABLED: "true"
```

Apply the config map:
```bash
kubectl apply -f appd-python-config.yaml
```

---

## 🐳 Step 3: Build and Push the Python Application Image

Use the provided Dockerfile to containerize your Python application.

**File:** `Dockerfile`
```dockerfile
FROM python:3.8.8-slim-buster

# Working Directory
WORKDIR /app

# Copy source code
COPY . app.py /app/

# Install dependencies
RUN pip install --upgrade pip
RUN pip install flask
RUN pip install --upgrade pytest

# Entry point
ENTRYPOINT [ "python" ]
CMD [ "app.py" ]
```

### Build the Docker image:
```bash
docker build -t <your-dockerhub-username>/hello-flask:1.0 .
```

### Push the image to Docker Hub:
```bash
docker push <your-dockerhub-username>/hello-flask:1.0
```

---

## 🚀 Step 4: Deploy Application with AppDynamics Agent

The deployment includes:
- **Init Container**: Copies AppDynamics agent binaries.
- **Proxy Container**: Handles communication between agent and controller.
- **Main App Container**: Runs your Python app with AppDynamics instrumentation.

**File:** `kube-hello-change.yaml`

```yaml
apiVersion: v1
kind: Service
metadata:
  name: hello-flask-service
spec:
  selector:
    app: hello-python
  ports:
  - protocol: "TCP"
    port: 8080
    targetPort: 8080
  type: LoadBalancer

---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hello-python
spec:
  selector:
    matchLabels:
      app: hello-python
  replicas: 3
  template:
    metadata:
      labels:
        app: hello-python
    spec:
      initContainers:
      - name: appd-python-init
        image: docker.io/appdynamics/python-agent-init:23.5.1
        command: ["cp", "-r", "/opt/appdynamics/.", "/opt/temp"]
        imagePullPolicy: Always
        volumeMounts:
        - mountPath: /opt/temp
          name: appd-python-init
      containers:
      - name: flask-app
        image: docker.io/<your-dockerhub-username>/hello-flask:1.0
        command: ["/bin/sh"]
        args: ["-c", "/opt/appdynamics-python/run-with-agent.sh"]
        env:
        - name: APP_ENTRY_POINT
          value: "python3 ./app.py"
        - name: APPDYNAMICS_AGENT_VERSION
          value: "23.5.1.5986"
        - name: APPDYNAMICS_AGENT_TIER_NAME
          value: "billing-python"
        - name: APPDYNAMICS_AGENT_REUSE_NODE_NAME
          value: "true"
        - name: APPDYNAMICS_AGENT_REUSE_NODE_NAME_PREFIX
          value: "Python"
        - name: APPDYNAMICS_AGENT_ACCOUNT_ACCESS_KEY
          valueFrom:
            secretKeyRef:
              key: access-key
              name: appd-agent-secret
        envFrom:
        - configMapRef:
            name: appd-python-config
        ports:
        - containerPort: 8080
        volumeMounts:
        - mountPath: /opt/appdynamics-python
          name: appd-python-init
      - name: proxy
        image: docker.io/appdynamics/dl-proxy:23.5.1
        env:
        - name: APPDYNAMICS_DEBUG_LOG
          value: "on"
        - name: APPDYNAMICS_LOGGING_LEVEL
          value: "debug"
        - name: APPDYNAMICS_TCP_COMM_HOST
          value: "0.0.0.0"
        - name: APPDYNAMICS_TCP_COMM_PORT
          value: "9091"
        - name: APPDYNAMICS_TCP_PORT_RANGE
          value: "10000-10100"
        ports:
        - containerPort: 9091
          protocol: TCP
        resources:
          limits:
            cpu: 500m
            memory: 900M
          requests:
            cpu: 400m
            memory: 600M
      volumes:
      - name: appd-python-init
        emptyDir: {}
      restartPolicy: Always
```

---

## 🧠 Step 5: Deploy All Resources

Apply all the manifests:

```bash
kubectl apply -f appd-agent-secret.yaml
kubectl apply -f appd-python-config.yaml
kubectl apply -f kube-hello-change.yaml
```

---

## ✅ Step 6: Validate Deployment

Check if all pods are running:
```bash
kubectl get pods
```

Check logs of your Flask app:
```bash
kubectl logs -f <pod-name> -c flask-app
```

You should see AppDynamics agent startup logs and your app running successfully.

---

## 🧭 Step 7: Verify in AppDynamics UI

- Login to your AppDynamics Controller.
- Navigate to **Applications → Python-App**.
- You should see **Tier: billing-python** with live metrics and transactions.

---

## 🧹 Cleanup

To remove all created resources:
```bash
kubectl delete -f kube-hello-change.yaml
kubectl delete -f appd-python-config.yaml
kubectl delete -f appd-agent-secret.yaml
```
