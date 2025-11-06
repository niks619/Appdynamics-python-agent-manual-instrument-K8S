FROM python:3.8.8-slim-buster

# Working Directory
WORKDIR /app

# Copy source code to working directory
COPY . app.py /app/

# Install packages from requirements.txt
# hadolint ignore=DL3013
RUN pip install --upgrade pip
RUN pip install flask
#RUN pip install --upgrade pytest
RUN pip install --upgrade pytest
ENTRYPOINT [ "python" ]
#CMD pyagent run --use-manual-proxy python3 app.py
CMD [ "app.py" ]
