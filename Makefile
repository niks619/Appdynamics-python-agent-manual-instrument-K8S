install:
	pip install --upgrade pip && \
	pip install -r requirements.txt

lint:
	docker run --rm -i hadolint/hadolint < Dockerfile
	pip install --upgrade pip && \
	pip install Flask==2.0.0 && \
	pip install pytest==7.1.0 && \
	pip install pylint==2.6.2 && \
	pip install pytest-cov==2.11.1

test:
	python -m pytest -vv --cov=app test_app.py

build:
	docker build -t flask-change:latest .

run:
	docker run -p 8080:8080 flask-change

invoke:
	curl http://127.0.0.1:8080/change/1/34

run-kube:
	kubectl apply -f kube-hello-change.yaml

all: install lint test

